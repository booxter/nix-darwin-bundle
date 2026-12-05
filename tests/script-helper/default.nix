{
  bashNonInteractive,
  bundle,
  runCommand,
  runCommandCC,
  writeTextFile,
}:
let
  helper = writeTextFile {
    name = "script-helper";
    destination = "/libexec/helper";
    executable = true;
    text = ''
      #!${bashNonInteractive}/bin/bash -e -u
      [[ $- == *e* && $- == *u* ]] || exit 1
      [[ $# == 2 && $1 == 'two words' && -z $2 && $MARK == passed ]] || exit 1
      printf '%s\n' "$BASH" "$0"
    '';
  };
  parent = runCommandCC "script-parent" { meta.mainProgram = "parent"; } ''
    mkdir -p "$out/bin"
    "$CC" '-DHELPER="${helper}/libexec/helper"' ${./parent.c} -o "$out/bin/parent"
  '';
in
runCommand "script-helper-relocation" { } ''
  root="$(pwd -P)/moved bundle"
  cp -R ${bundle parent} "$root"
  mkdir elsewhere
  cd elsewhere
  script="$root${helper}/libexec/helper"
  printf '%s\n' "$root${bashNonInteractive}/bin/bash" "$script" > expected
  env -i "$root/bin/parent" spawn
  diff -u expected spawned
  env -i "$root/bin/parent" exec > executed
  diff -u expected executed

  ln -s "$script" helper
  printf '%s\n' "$root${bashNonInteractive}/bin/bash" ./helper > expected
  env -i HELPER_PATH=./helper "$root/bin/parent" spawn
  diff -u expected spawned
  env -i HELPER_PATH=./helper "$root/bin/parent" exec > executed
  diff -u expected executed

  chmod a-x "$script"
  for method in spawn exec; do
    env -i "$root/bin/parent" "$method" denied
    env -i HELPER_PATH=./helper "$root/bin/parent" "$method" denied
  done
  touch "$out"
''
