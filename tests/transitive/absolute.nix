{ runCommandCC, zstd }:
runCommandCC "absolute-bridge" { buildInputs = [ zstd ]; } ''
  mkdir -p "$out/lib"
  "$CC" -dynamiclib -install_name "$out/lib/libbridge.dylib" \
    ${./bridge.c} -lzstd -o "$out/lib/libbridge.dylib"
''
