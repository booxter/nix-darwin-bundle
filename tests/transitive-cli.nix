{
  bundle,
  cctools,
  lib,
  rcodesign,
  runCommand,
  runCommandCC,
  useLoaderPath ? false,
  zstd,
}:
let
  bridge =
    runCommandCC "bridge"
      {
        buildInputs = [ zstd ];
        nativeBuildInputs = lib.optionals useLoaderPath [
          cctools
          rcodesign
        ];
      }
      ''
        mkdir -p "$out/lib"
        zstd=-lzstd
        ${lib.optionalString useLoaderPath ''
          # Link the bridge against a dylib that advertises a loader-relative install name.
          mkdir -p "$out/lib/nested"
          zstd="$out/lib/nested/libzstd.dylib"
          cp -L ${lib.getLib zstd}/lib/libzstd.dylib "$zstd"
          chmod u+w "$zstd"
          install_name_tool -id @loader_path/nested/libzstd.dylib "$zstd"
          rcodesign sign "$zstd"
        ''}
        "$CC" -dynamiclib -install_name "$out/lib/libbridge.dylib" \
          ${./transitive/bridge.c} "$zstd" -o "$out/lib/libbridge.dylib"
      '';
  probe = runCommandCC "transitive-probe" { meta.mainProgram = "probe"; } ''
    mkdir -p "$out/bin"
    "$CC" ${./transitive/probe.c} -L${bridge}/lib -lbridge -o "$out/bin/probe"
  '';
in
runCommand "transitive-cli" { } ''
  cp -R ${bundle probe} "moved bundle"
  root=$(realpath "moved bundle")
  "$root/bin/probe" > loaded
  while IFS= read -r image; do
    if [[ "$(realpath "$image")" != "$root/"* ]]; then
      echo "Loaded dylib from outside the moved bundle: $image" >&2
      exit 1
    fi
  done < loaded
  touch "$out"
''
