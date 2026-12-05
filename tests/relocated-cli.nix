{
  bundle,
  runCommand,
  runCommandCC,
}:
let
  probe = runCommandCC "bundle-probe" { meta.mainProgram = "probe"; } ''
    mkdir -p "$out/bin"
    "$CC" ${./probe.c} -o "$out/bin/probe"
  '';
  bundled = bundle probe;
in
runCommand "relocated-cli" { } ''
  if [[ ${bundled} == ${probe} ]]; then
    echo "Bundler returned the original package" >&2
    exit 1
  fi

  cp -R ${bundled} "moved bundle"
  executable="$PWD/moved bundle/bin/probe"
  [[ "$(realpath "$executable")" == "$PWD/moved bundle/"* ]]
  actual=$("$executable")
  [[ "$actual" == "bundle-ok" ]]
  touch "$out"
''
