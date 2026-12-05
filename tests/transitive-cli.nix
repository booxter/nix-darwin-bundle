{ bundle, runCommand }:
probe:
runCommand "${probe.name}-relocation" { } ''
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
