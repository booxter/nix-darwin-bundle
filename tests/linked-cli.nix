{
  bundle,
  runCommand,
  runCommandCC,
  zstd,
}:
let
  probe =
    runCommandCC "linked-probe"
      {
        buildInputs = [ zstd ];
        meta.mainProgram = "linked-probe";
      }
      ''
        mkdir -p "$out/bin"
        "$CC" ${./linked-probe.c} -lzstd -o "$out/bin/linked-probe"
      '';
in
runCommand "linked-cli" { } ''
  cp -R ${bundle probe} "moved bundle"
  loaded=$("./moved bundle/bin/linked-probe")
  if [[ "$(realpath "$loaded")" != "$(realpath "moved bundle")/"* ]]; then
    echo "Loaded libzstd from outside the moved bundle: $loaded" >&2
    exit 1
  fi
  touch "$out"
''
