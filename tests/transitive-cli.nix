{
  bundle,
  runCommand,
  runCommandCC,
}:
bridge:
let
  probe = runCommandCC "transitive-probe" { meta.mainProgram = "probe"; } ''
    mkdir -p "$out/bin"
    "$CC" ${./transitive/probe.c} -L${bridge}/lib -lbridge -o "$out/bin/probe"
  '';
in
runCommand "${bridge.name}-relocation" { } ''
  cp -R ${bundle probe} "moved bundle"
  root=$(realpath "moved bundle")
  "$root/bin/probe" > loaded
  while IFS= read -r image; do
    if [[ "$(realpath "$image")" != "$root/"* ]]; then
      echo "Loaded dylib from outside the moved bundle: $image" >&2
      exit 1
    fi
  done < loaded
  touch "$out"
''
