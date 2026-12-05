{ bundle, callPackage }:
let
  check = path: callPackage path { inherit bundle; };
in
{
  relocated-cli = check ./relocated-cli.nix;
  linked-cli = check ./linked-cli.nix;
  transitive-cli = check ./transitive-cli.nix;
}
