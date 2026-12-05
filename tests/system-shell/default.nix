{
  archiveBundle,
  runCommand,
  runCommandCC,
}:
let
  parent = runCommandCC "system-shell-parent" { meta.mainProgram = "parent"; } ''
    mkdir -p "$out/bin" "$out/share"
    "$CC" ${./parent.c} -o "$out/bin/parent"
    echo 'store data' > "$out/share/message"
    cat > "$out/bin/helper" <<'SH'
    #!/bin/sh -eu
    IFS= read -r message < "$DATA"
    printf 'helper: %s, %s\n' "$message" "$1"
    exit 37
    SH
    chmod +x "$out/bin/helper"
  '';
  original = builtins.unsafeDiscardStringContext parent.outPath;
in
runCommand "system-shell-relocation" { } ''
  root="$(pwd -P)/moved bundle:'shell"
  mkdir "$root" elsewhere
  tar -xf ${archiveBundle parent} -C "$root"
  cd elsewhere

  helper="${original}/bin/helper"
  data="${original}/share/message"
  [[ ! -x "$helper" && ! -r "$data" ]]

  status=0
  env -i DATA="$data" HELPER="$helper" "$root/bin/parent" '
    IFS= read -r message < "$DATA" || exit 1
    printf "shell: %s\n" "$message"
    exec "$HELPER" "two words"
  ' > actual || status=$?
  [[ $status == 37 ]]
  printf '%s\n' 'shell: store data' 'helper: store data, two words' > expected
  diff -u expected actual
  touch "$out"
''
