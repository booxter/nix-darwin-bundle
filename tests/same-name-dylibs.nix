{
  bundle,
  runCommand,
  runCommandCC,
  writeText,
}:
let
  library =
    name: version:
    let
      source = writeText "${name}.c" "int ${name}_version(void) { return ${toString version}; }";
    in
    runCommandCC "${name}-version" { } ''
      mkdir -p "$out/lib"
      "$CC" -dynamiclib ${source} -install_name "$out/lib/libversion.dylib" -o "$out/lib/libversion.dylib"
    '';
  first = library "first" 1;
  second = library "second" 2;
  source = writeText "versions.c" ''
    #include <stdio.h>

    int first_version(void);
    int second_version(void);

    int main(void)
    {
        printf("%d %d\n", first_version(), second_version());
        return 0;
    }
  '';
  host = runCommandCC "versions" { meta.mainProgram = "versions"; } ''
    mkdir -p "$out/bin"
    "$CC" ${source} ${first}/lib/libversion.dylib ${second}/lib/libversion.dylib -o "$out/bin/versions"
  '';
in
runCommand "same-name-dylibs" { } ''
  cp -R ${bundle host} "moved bundle"
  actual=$(env -i "./moved bundle/bin/versions")
  [[ "$actual" == "1 2" ]]
  touch "$out"
''
