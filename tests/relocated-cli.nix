{
  bundle,
  runCommand,
  runCommandCC,
}:
let
  probe = runCommandCC "bundle-probe" { meta.mainProgram = "probe"; } ''
    mkdir -p "$out/bin" "$out/share"
    echo original > "$out/share/message"
    "$CC" ${./probe.c} -o "$out/bin/probe"
  '';
in
runCommand "relocated-cli" { } ''
  root="$(pwd -P)/moved bundle"
  cp -R ${bundle probe} "$root"
  message="$root${probe}/share/message"
  chmod u+w "$message"
  echo bundle-ok > "$message"
  mkdir elsewhere
  cd elsewhere
  actual=$(env -i "$root/bin/probe")
  [[ "$actual" == "bundle-ok" ]]
  [[ "$(PATH="$root/bin" probe --argv0)" == "$root${probe}/bin/probe" ]]
  actual=$(exec -a custom-name "$root/bin/probe" --argv0)
  [[ "$actual" == custom-name ]]
  ln -s "$root/bin/probe" alias
  [[ "$(./alias --argv0)" == ./alias ]]
  touch "$out"
''
