import os
from pathlib import Path
import stat
import subprocess
import sys

import lief


STORE = Path("/nix/store")
FILE_TYPE = lief.MachO.Header.FILE_TYPE


def store_relative(name, path, store):
    """Locate an original absolute store path relative to the copied image."""
    target = Path(name)
    if target.is_relative_to(STORE):
        return os.path.relpath(store / target.relative_to(STORE), path.parent)
    return None


def rewrite_commands(image, path, store, interposer):
    if image.header.file_type not in (FILE_TYPE.EXECUTE, FILE_TYPE.DYLIB, FILE_TYPE.BUNDLE):
        return False

    # Relative install names already work in the mirrored store, including
    # @rpath imports that inherit a run path from another image.
    changed = False
    for library in image.libraries:
        relative = store_relative(library.name, path, store)
        if relative is not None:
            library.name = "@loader_path/" + relative
            changed = True
    for rpath in image.rpaths:
        relative = store_relative(rpath.path, path, store)
        if relative is not None:
            rpath.path = "@loader_path/" + relative
            changed = True

    if image.header.file_type == FILE_TYPE.EXECUTE:
        name = "@executable_path/" + os.path.relpath(interposer, path.parent)
        if not any(lib.name == name for lib in image.libraries):
            if image.add_library(name) is None:
                raise ValueError(f"could not link the store interposer into {path}")
            changed = True
    return changed


def make_writable(path):
    path.chmod(path.stat().st_mode | stat.S_IWUSR)


def rewrite_image(path, store, interposer):
    images = lief.MachO.parse(path)
    # A universal static archive is a fat container with no Mach-O images.
    if images is None:
        raise ValueError(f"could not read Mach-O image {path}")
    changed = False
    for image in images:
        if rewrite_commands(image, path, store, interposer):
            changed = True
    if changed:
        make_writable(path.parent)
        make_writable(path)
        images.write(path)
        subprocess.run(["rcodesign", "sign", path], check=True)


def check_entrypoint(executable):
    if not executable.is_file() or not os.access(executable, os.X_OK):
        raise ValueError(f"missing or non-executable entry point: {executable}")
    with executable.open("rb") as file:
        if file.read(2) == b"#!":
            return
    images = lief.MachO.parse(executable) if lief.is_macho(executable) else None
    if not images or not all(image.header.file_type == FILE_TYPE.EXECUTE for image in images):
        raise ValueError(f"expected a Mach-O executable or script: {executable}")


def relocate(bundle, executable):
    check_entrypoint(executable)
    store = bundle / "nix/store"
    interposer = bundle / "libexec/libredirect.dylib"
    rewrite_image(bundle / "bin" / executable.name, store, interposer)

    # Nix copied the full transitive closure, so every store target is already
    # in place and one walk suffices regardless of dependency order.
    for directory, _, files in store.walk():
        for name in files:
            path = directory / name
            if path.is_symlink():
                relative = store_relative(path.readlink(), path, store)
                if relative is not None:
                    make_writable(directory)
                    path.unlink()
                    path.symlink_to(relative)
            elif path.is_file() and lief.is_macho(path):
                rewrite_image(path, store, interposer)


if __name__ == "__main__":
    relocate(Path(sys.argv[1]), Path(sys.argv[2]))
