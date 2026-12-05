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
  bundled = bundle parent;
in
{
  # After a macOS upgrade, use nix build --rebuild to compare against the builder's new libc.
  path-search-libc =
    runCommand "path-search-libc"
      {
        nativeProbe = "${parent}/bin/parent";
        bundledProbe = "${bundled}/bin/parent";
      }
      ''
        bash ${./libc.sh}
        touch "$out"
      '';

  path-search = runCommand "path-search-relocation" { } ''
    root="$(pwd -P)/moved bundle:1"
    cp -R ${bundled} "$root"
    mkdir elsewhere
    cd elsewhere
    chmod u+w "$root${first}/bin"
    printf 'echo plain-helper\n' > "$root${first}/bin/plain-helper"
    chmod +x "$root${first}/bin/plain-helper"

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
    for method in exec spawn; do
      check ${first} @helpers helper
      check ${second} "${second}/bin:${first}/bin" helper
      check ${second} "${first}/bin" ${second}/bin/helper
      chmod a-x "$root${first}/bin/helper"
      check ${second} @helpers helper
      chmod u+x "$root${first}/bin/helper"

      [[ "$(run @helpers plain-helper)" == plain-helper ]]
    done
    touch "$out"
  '';
}
