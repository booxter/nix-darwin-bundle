{
  bashNonInteractive,
  bundle,
  runCommand,
}:
let
  script = runCommand "script-cli" { meta.mainProgram = "probe"; } ''
    mkdir -p "$out/bin" "$out/share"
    echo original > "$out/share/message"
    cat > "$out/bin/probe" <<'SCRIPT'
    #!${bashNonInteractive}/bin/bash -eu
    [[ $# == 2 && $1 == 'two words' && -z $2 && $MARK == passed ]] || exit 1
    IFS= read -r message < "''${0%/*}/../share/message"
    printf '%s\n' "$BASH" "$message"
    exit 37
    SCRIPT
    chmod +x "$out/bin/probe"
  '';
in
runCommand "script-cli-relocation" { } ''
  root="$(pwd -P)/moved bundle"
  cp -R ${bundle script} "$root"
  data="$root${script}/share/message"
  chmod u+w "$data"
  echo relocated > "$data"

  mkdir elsewhere
  cd elsewhere
  status=0
  env -i MARK=passed "$root/bin/probe" 'two words' "" > actual || status=$?
  if [[ $status != 37 ]]; then
    echo "Expected the script to exit with 37, got $status" >&2
    exit 1
  fi
  printf '%s\n' "$root${bashNonInteractive}/bin/bash" relocated > expected
  diff -u expected actual
  touch "$out"
''
