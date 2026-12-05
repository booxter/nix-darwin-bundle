{
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

  outputs =
    { self, nixpkgs, ... }:
    let
      pkgs = nixpkgs.legacyPackages.aarch64-darwin;
      bundler = pkgs.buildGoModule {
        pname = "nix-darwin-bundle";
        version = "0";
        src = ./bundler;
        vendorHash = null;
      };
      storeOpen = pkgs.runCommandCC "store-open.dylib" { } ''
        "$CC" -dynamiclib -Wall -Wextra -Werror \
          -install_name @executable_path/../libexec/store-open.dylib \
          ${./runtime/store-open.c} -o "$out"
      '';
      python = pkgs.python3.withPackages (ps: [ ps.lief ]);
    in
    {
      bundlers.aarch64-darwin.default =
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
            install -Dm755 ${storeOpen} "$out/libexec/store-open.dylib"
            program="$out/bin/''${executable##*/}"
            ${python}/bin/python ${./runtime/link.py} "$program"
            rcodesign sign "$program"

            mkdir -p "$out/nix/store"
            while IFS= read -r path; do
              cp -R "$path" "$out/nix/store/"
            done < "$closure/store-paths"
          '';
      checks.aarch64-darwin = import ./tests {
        inherit (pkgs) callPackage;
        bundle = self.bundlers.aarch64-darwin.default;
      };
      formatter.aarch64-darwin = pkgs.nixfmt-tree;
    };
}
