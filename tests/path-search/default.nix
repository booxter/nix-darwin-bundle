{
  bashNonInteractive,
  bundle,
  runCommand,
  runCommandCC,
  writeTextFile,
}:
let
  helper =
    name:
    writeTextFile {
      inherit name;
      destination = "/bin/helper";
      executable = true;
      text = ''
        #!${bashNonInteractive}/bin/bash -eu
        [[ $# == 3 && $2 == 'two words' && -z $3 ]]
        if [[ $1 == spawn ]]; then
          [[ ! -v PARENT_MARK ]]
          exec >&9
        else
          [[ $PARENT_MARK == passed && $PATH == "$EXPECTED_PATH" ]]
        fi
        printf '%s\n' "$0" "$BASH"
      '';
    };
  first = helper "first-helper";
  second = helper "second-helper";
  parent = runCommandCC "path-search-parent" { meta.mainProgram = "parent"; } ''
    mkdir -p "$out/bin"
    "$CC" '-DHELPER_PATH="${first}/bin:${second}/bin"' ${./parent.c} -o "$out/bin/parent"
  '';
in
runCommand "path-search-relocation" { } ''
  root="$(pwd -P)/moved bundle:1"
  cp -R ${bundle parent} "$root"
  mkdir elsewhere
  cd elsewhere
  chmod u+w "$root${first}/bin"
  printf 'echo plain-helper\n' > "$root${first}/bin/plain-helper"
  chmod +x "$root${first}/bin/plain-helper"
  printf 'echo from-cwd\n' > local-helper
  chmod +x local-helper
  printf -v long_dir '%01100d' 0

  run() {
    env -i PARENT_MARK=passed "$root/bin/parent" "$method" "$@"
  }
  check() {
    local expected=$1
    shift
    run "$@" "$method" 'two words' "" > actual
    printf '%s\n' "$root$expected/bin/helper" "$root${bashNonInteractive}/bin/bash" > expected
    diff -u expected actual
  }
  expect_error() {
    local expected=$1 status=0
    shift
    run "$@" || status=$?
    if [[ $status != "$expected" ]]; then
      echo "$method $*: expected error $expected, got $status" >&2
      exit 1
    fi
  }
  for method in exec spawn; do
    check ${first} @helpers helper
    check ${second} "${second}/bin:${first}/bin" helper
    check ${second} "${first}/bin" ${second}/bin/helper
    chmod a-x "$root${first}/bin/helper"
    check ${second} @helpers helper
    expect_error 13 "${first}/bin:/missing" helper # EACCES
    chmod u+x "$root${first}/bin/helper"

    expect_error 2 @helpers absent-helper # ENOENT
    [[ "$(run '/missing::/also-missing' local-helper)" == from-cwd ]]
    [[ "$(run /missing ./local-helper)" == from-cwd ]]
    [[ "$(run @helpers plain-helper)" == plain-helper ]]
    [[ "$(run @unset sh -c 'echo default-path')" == default-path ]]

    if [[ $method == exec ]]; then
      check ${first} "$long_dir:${first}/bin" helper 2> diagnostic
      grep -q 'path too long' diagnostic
    else
      expect_error 63 "$long_dir:${first}/bin" helper # ENAMETOOLONG
    fi
  done
  touch "$out"
''
