{
  bundle,
  runCommand,
  runCommandCC,
  writeTextDir,
}:
let
  data = writeTextDir "share/message" "original";
  probe =
    name: source:
    runCommandCC name { meta.mainProgram = "probe"; } ''
      mkdir -p "$out/bin"
      "$CC" '-DSTORE_DIR="${data}/share"' ${source} -o "$out/bin/probe"
    '';

  check =
    name: source: exercise:
    let
      bundled = bundle (probe name source);
    in
    runCommand "${name}-relocation" { } ''
      root="$PWD/moved bundle:1"
      cp -R ${bundled} "$root"
      dir="$root${data}/share"
      chmod u+w "$dir"
      mkdir "$dir/new" elsewhere
      cd elsewhere
      run() {
        env -i "$root/bin/probe" "$@"
      }
      ${exercise bundled}
      touch "$out"
    '';
in
{
  store-stdio = check "store-stdio" ./stdio.c (bundled: ''
    printf relocated > "$dir/new/message"
    [[ "$(run)" == relocated ]]

    printf override > message
    [[ "$(env -i "NIX_REDIRECTS=${data}/share/new=$PWD" "$root/bin/probe")" == override ]]

    # An explicit path inside a bundle that is itself in /nix/store is already usable.
    [[ "$(env -i ${bundled}/bin/probe ${bundled}${data}/share/message)" == original ]]
  '');

  store-directory = check "store-directory" ./directory.c (_: ''
    touch "$dir/new/relocated"
    [[ "$(run)" == relocated ]]
  '');

  store-write = check "store-write" ./write.c (_: ''
    run
    [[ "$(cat "$dir/new/created")" == relocated ]]
    [[ ! -e "$dir/new/scratch" ]]
  '');

  store-helper = check "store-helper" ./helper.c (_: ''
    printf '%s\n' '#!/bin/sh' 'echo "bundled-$1"' > "$dir/new/helper"
    chmod +x "$dir/new/helper"
    [[ "$(run)" == $'bundled-spawn\nbundled-exec' ]]
  '');
}
