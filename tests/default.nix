{
  bundle,
  callPackage,
  runCommand,
}:
let
  check = path: callPackage path { inherit bundle; };
  archiveBundle =
    drv:
    runCommand "${drv.name}-bundle.tar.gz" { allowedReferences = [ ]; } ''
      tar -C ${bundle drv} -czf "$out" .
    '';
  isolatedCheck = path: callPackage path { inherit archiveBundle; };
  checkProbe = check ./transitive-cli.nix;
  checkBridge = bridge: checkProbe (callPackage ./transitive/probe.nix { inherit bridge; });
in
{
  relocated-cli = check ./relocated-cli.nix;
  groff = isolatedCheck ./groff.nix;
  system-shell = isolatedCheck ./system-shell;
  store-symlink = isolatedCheck ./store-symlink;
  script-cli = check ./script-cli.nix;
  linked-cli = check ./linked-cli.nix;
  same-name-dylibs = check ./same-name-dylibs.nix;
  transitive-cli = checkBridge (callPackage ./transitive/absolute.nix { });
  loader-path = checkBridge (callPackage ./transitive/loader-path.nix { });
  executable-path = checkProbe (callPackage ./transitive/executable-path.nix { });
  rpath = checkProbe (callPackage ./transitive/rpath.nix { });
  native-helper = check ./native-helper;
  script-helper = check ./script-helper;
  inherit (check ./path-search) path-search path-search-libc;
  dlopen = check ./dlopen;
  inherit (check ./store-open.nix) store-open compact-header;
  inherit (check ./store-paths)
    store-stdio
    store-directory
    store-write
    store-helper
    ;
}
