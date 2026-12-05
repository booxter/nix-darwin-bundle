{
  cctools,
  lib,
  rcodesign,
  runCommandCC,
  zstd,
}:
runCommandCC "loader-path-bridge"
  {
    buildInputs = [ zstd ];
    nativeBuildInputs = [
      cctools
      rcodesign
    ];
  }
  ''
    mkdir -p "$out/lib/nested"
    sibling="$out/lib/nested/libzstd.dylib"
    cp -L ${lib.getLib zstd}/lib/libzstd.dylib "$sibling"
    chmod u+w "$sibling"
    install_name_tool -id @loader_path/nested/libzstd.dylib "$sibling"
    rcodesign sign "$sibling"

    "$CC" -dynamiclib -install_name "$out/lib/libbridge.dylib" \
      ${./bridge.c} "$sibling" -o "$out/lib/libbridge.dylib"
  ''
