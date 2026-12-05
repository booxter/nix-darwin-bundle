pkgs:
let
  bundler = pkgs.buildGoModule {
    pname = "nix-darwin-bundle";
    version = "0";
    src = ./bundler;
    vendorHash = null;
  };
  libredirect = pkgs.libredirect.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [
      ./runtime/libredirect/open-mode.patch
      ./runtime/libredirect/long-paths.patch
      ./runtime/libredirect/lazy-init.patch
      ./runtime/libredirect/bundle-store.patch
      ./runtime/libredirect/system.patch
      ./runtime/libredirect/dlopen.patch
      ./runtime/libredirect/script-helpers.patch
    ];
  });
  # LIEF can grow the Mach-O header when its padding is too small for the interposer load command.
  python = pkgs.python3.withPackages (ps: [ ps.lief ]);
in
drv:
pkgs.runCommand "${drv.name}-bundle"
  {
    executable = pkgs.lib.getExe drv;
    closure = pkgs.closureInfo { rootPaths = [ drv ]; };
    nativeBuildInputs = [
      pkgs.cctools
      pkgs.rcodesign
    ];
  }
  ''
    ${bundler}/bin/nix-darwin-bundle "$executable" "$out"
    redirect="$out/libexec/libredirect.dylib"
    install -Dm755 ${libredirect}/lib/libredirect.dylib "$redirect"
    install_name_tool -id @executable_path/../libexec/libredirect.dylib "$redirect"
    rcodesign sign "$redirect"

    mkdir -p "$out/nix/store"
    while IFS= read -r path; do
      cp -R "$path" "$out/nix/store/"
    done < "$closure/store-paths"

    ${python}/bin/python ${./runtime/relocate.py} "$out" "$out/bin/''${executable##*/}"
  ''
