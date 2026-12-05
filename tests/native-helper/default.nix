{
  bundle,
  callPackage,
  cctools,
  rcodesign,
  runCommand,
  runCommandCC,
  writeTextDir,
}:
let
  bridge = callPackage ../transitive/absolute.nix { };
  data = writeTextDir "share/message" "original";
  helper =
    runCommandCC "native-helper"
      {
        nativeBuildInputs = [
          cctools
          rcodesign
        ];
      }
      ''
        mkdir -p "$out/libexec/tools"
        program="$out/libexec/tools/helper"
        "$CC" '-DMESSAGE="${data}/share/message"' ${./helper.c} \
          -L${bridge}/lib -lbridge -Wl,-rpath,${bridge}/lib -o "$program"
        install_name_tool -change ${bridge}/lib/libbridge.dylib @rpath/libbridge.dylib "$program"
        rcodesign sign "$program"
      '';
  helperLink = runCommand "native-helper-link" { } ''
    mkdir -p "$out/bin"
    ln -s ${helper}/libexec/tools/helper "$out/bin/helper"
  '';
  parent = runCommandCC "native-helper-parent" { meta.mainProgram = "parent"; } ''
    mkdir -p "$out/bin"
    "$CC" '-DHELPER="${helperLink}/bin/helper"' ${./parent.c} -o "$out/bin/parent"
  '';
in
runCommand "native-helper-relocation" { } ''
  root="$(pwd -P)/moved bundle"
  cp -R ${bundle parent} "$root"
  chmod u+w "$root${data}/share/message"
  printf relocated > "$root${data}/share/message"

  mkdir elsewhere
  cd elsewhere
  env -i "$root/bin/parent" > loaded
  mapfile -t lines < loaded
  if [[ ''${#lines[@]} != 3 || ''${lines[0]} != relocated ]]; then
    echo "Expected bundled data and two loaded dylibs, got:" >&2
    cat loaded >&2
    exit 1
  fi
  for path in "''${lines[@]:1}"; do
    if [[ "$(realpath "$path")" != "$root/nix/store/"* ]]; then
      echo "Helper loaded a dylib outside the bundled store: $path" >&2
      exit 1
    fi
  done
  touch "$out"
''
