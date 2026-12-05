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
  touch "$out"
''
