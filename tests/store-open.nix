{
  bundle,
  runCommand,
  runCommandCC,
  writeTextDir,
}:
let
  data = writeTextDir "share/message.txt" "original";
  message = "${data}/share/message.txt";
  probe = runCommandCC "store-open-probe" { meta.mainProgram = "probe"; } ''
    mkdir -p "$out/bin"
    "$CC" '-DMESSAGE_PATH="${message}"' ${./store-open.c} -o "$out/bin/probe"
  '';
in
runCommand "store-open-relocation" { } ''
  cp -R ${bundle probe} "moved bundle"
  root="$PWD/moved bundle"
  chmod u+w "$root${message}"
  printf relocated > "$root${message}"

  mkdir elsewhere
  cd elsewhere
  actual=$("$root/bin/probe")
  if [[ "$actual" != relocated ]]; then
    echo "Expected the bundled file, read '$actual'" >&2
    exit 1
  fi
  touch "$out"
''
