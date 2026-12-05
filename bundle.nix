pkgs:
let
  libredirect = pkgs.libredirect.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [
      ./runtime/libredirect/open-mode.patch
      ./runtime/libredirect/fopen-darwin.patch
      ./runtime/libredirect/symlink.patch
      ./runtime/libredirect/long-paths.patch
      ./runtime/libredirect/lazy-init.patch
      ./runtime/libredirect/bundle-store.patch
      ./runtime/libredirect/system.patch
      ./runtime/libredirect/dlopen.patch
      ./runtime/libredirect/script-helpers.patch
      ./runtime/libredirect/path-search.patch
      ./runtime/libredirect/relative-scripts.patch
      ./runtime/libredirect/bundled-shell.patch
    ];
    env = (old.env or { }) // {
      C_INCLUDE_PATH = "${pkgs.darwin.xnuHeaders}/include";
    };
  });
  # LIEF can grow the Mach-O header when its padding is too small for the interposer load command.
  python = pkgs.python3.withPackages (ps: [ ps.lief ]);
in
drv:
pkgs.runCommandCC "${drv.name}-bundle"
  {
    executable = pkgs.lib.getExe drv;
    closure = pkgs.closureInfo {
      rootPaths = [
        drv
        pkgs.bashNonInteractive
      ];
    };
    nativeBuildInputs = [
      pkgs.cctools
      pkgs.rcodesign
    ];
  }
  ''
    program="$out/bin/''${executable##*/}"
    mkdir -p "$out/bin"
    printf '%s\0' "$executable" > program-path
    "$CC" -std=c23 --embed-dir=. ${./runtime/launcher.c} -o "$program"

    redirect="$out/libexec/libredirect.dylib"
    install -Dm755 ${libredirect}/lib/libredirect.dylib "$redirect"
    install_name_tool -id @executable_path/../libexec/libredirect.dylib "$redirect"
    rcodesign sign "$redirect"
    ln -s "..${pkgs.bashNonInteractive}/bin/sh" "$out/libexec/sh"

    mkdir -p "$out/nix/store"
    while IFS= read -r path; do
      cp -R "$path" "$out/nix/store/"
    done < "$closure/store-paths"

    ${python}/bin/python ${./runtime/relocate.py} "$out" "$executable"
  ''
