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
    in
    {
      bundlers.aarch64-darwin.default =
        drv:
        pkgs.runCommand "${drv.name}-bundle"
          {
            executable = pkgs.lib.getExe drv;
            nativeBuildInputs = [
              pkgs.cctools
              pkgs.rcodesign
            ];
          }
          ''
            ${bundler}/bin/nix-darwin-bundle "$executable" "$out"
          '';
      checks.aarch64-darwin.relocated-cli = pkgs.callPackage ./tests/relocated-cli.nix {
        bundle = self.bundlers.aarch64-darwin.default;
      };
      checks.aarch64-darwin.linked-cli = pkgs.callPackage ./tests/linked-cli.nix {
        bundle = self.bundlers.aarch64-darwin.default;
      };
      formatter.aarch64-darwin = pkgs.nixfmt-tree;
    };
}
