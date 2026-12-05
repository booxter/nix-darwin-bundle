{
  bundle,
  runCommand,
  runCommandCC,
  zstd,
}:
let
  state = runCommandCC "plugin-state" { } ''
    mkdir -p "$out/lib"
    "$CC" -dynamiclib ${./state.c} -install_name "$out/lib/libstate.dylib" -o "$out/lib/libstate.dylib"
  '';
  plugins = runCommandCC "dlopen-plugins" { buildInputs = [ zstd ]; } ''
    dir="$out/plugins"
    mkdir -p "$dir/deps"
    "$CC" -dynamiclib ${./sibling.c} -o "$dir/deps/sibling.dylib"
    "$CC" -bundle ${./plugin.c} ${../transitive/bridge.c} -lzstd ${state}/lib/libstate.dylib \
      -Wl,-rpath,@loader_path/deps -o "$dir/probe.so"
  '';
  host = runCommandCC "dlopen-host" { meta.mainProgram = "host"; } ''
    mkdir -p "$out/bin"
    "$CC" '-DPLUGIN="${plugins}/plugins/probe.so"' ${./host.c} ${state}/lib/libstate.dylib -o "$out/bin/host"
  '';
in
runCommand "dlopen-relocation" { } ''
  root="$(pwd -P)/moved bundle"
  cp -R ${bundle host} "$root"
  mkdir elsewhere
  cd elsewhere

  for name in @loader_path/deps/sibling.dylib @rpath/sibling.dylib; do
    env -i "$root/bin/host" "$name" > loaded
    mapfile -t images < loaded
    if [[ ''${#images[@]} != 3 ||
          "$(realpath "''${images[0]}")" != "$root${plugins}/plugins/probe.so" ||
          "$(realpath "''${images[1]}")" != "$root${plugins}/plugins/deps/sibling.dylib" ||
          "$(realpath "''${images[2]}")" != "$root/nix/store/"*/lib/libzstd*.dylib ]]; then
      echo "Unexpected images loaded for $name" >&2
      cat loaded >&2
      exit 1
    fi
  done
  touch "$out"
''
