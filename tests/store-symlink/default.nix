{
  archiveBundle,
  runCommand,
  runCommandCC,
}:
let
  probe = runCommandCC "symlink-probe" { meta.mainProgram = "probe"; } ''
    mkdir -p "$out/bin" "$out/share"
    "$CC" ${./probe.c} -o "$out/bin/probe"
    echo 'bundled data' > "$out/share/message"
    ln -s "$out/share/message" "$out/bin/current"
    ln -s 'missing target' "$out/bin/dangling"
  '';
  original = builtins.unsafeDiscardStringContext probe.outPath;
in
runCommand "store-symlink-relocation" { } ''
  root="$(pwd -P)/moved bundle"
  mkdir "$root" elsewhere
  tar -xf ${archiveBundle probe} -C "$root"
  cd elsewhere

  bin="${original}/bin"
  [[ ! -L "$bin/current" && ! -r "${original}/share/message" ]]
  target=$(env -i "$root/bin/probe" "$bin/current")
  [[ "$target" == "$(readlink "$root$bin/current")" ]]
  [[ "$(cat "$root$bin/$target")" == 'bundled data' ]]
  [[ "$(env -i "$root/bin/probe" "$bin/dangling")" == 'missing target' ]]
  touch "$out"
''
