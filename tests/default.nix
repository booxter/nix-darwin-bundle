{ bundle, callPackage }:
let
  check = path: callPackage path { inherit bundle; };
  checkBridge = check ./transitive-cli.nix;
in
{
  relocated-cli = check ./relocated-cli.nix;
  linked-cli = check ./linked-cli.nix;
  transitive-cli = checkBridge (callPackage ./transitive/absolute.nix { });
  loader-path = checkBridge (callPackage ./transitive/loader-path.nix { });
}
