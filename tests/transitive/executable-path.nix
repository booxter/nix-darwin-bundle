{
  cctools,
  lib,
  rcodesign,
  runCommandCC,
  zstd,
}:
runCommandCC "executable-path-probe"
  {
    meta.mainProgram = "probe";
    buildInputs = [ zstd ];
    nativeBuildInputs = [
      cctools
      rcodesign
    ];
  }
  ''
    mkdir -p "$out/bin" "$out/lib/bridge" "$out/private"
    leaf="$out/private/libzstd.dylib"
    cp -L ${lib.getLib zstd}/lib/libzstd.dylib "$leaf"
    chmod u+w "$leaf"
    install_name_tool -id @executable_path/../private/libzstd.dylib "$leaf"
    rcodesign sign "$leaf"

    # Only the executable's directory resolves ../private to the leaf.
    bridge="$out/lib/bridge/libbridge.dylib"
    "$CC" -dynamiclib -install_name "$bridge" ${./bridge.c} "$leaf" -o "$bridge"
    "$CC" ${./probe.c} "$bridge" -o "$out/bin/probe"
  ''
