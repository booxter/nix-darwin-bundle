{
  cctools,
  lib,
  rcodesign,
  runCommandCC,
  writeText,
  zstd,
}:
let
  decoy = writeText "decoy.c" "unsigned ZSTD_versionNumber(void) { return 0; }";
in
runCommandCC "rpath-probe"
  {
    meta.mainProgram = "probe";
    nativeBuildInputs = [
      cctools
      rcodesign
    ];
  }
  ''
    mkdir -p "$out/bin" "$out/lib/bridge" "$out/private" "$out/fallback"
    leaf="$out/private/libleaf.dylib"
    cp -L ${lib.getLib zstd}/lib/libzstd.dylib "$leaf"
    chmod u+w "$leaf"
    install_name_tool -id @rpath/libleaf.dylib "$leaf"
    rcodesign sign "$leaf"
    "$CC" -dynamiclib -install_name @rpath/libleaf.dylib \
      ${decoy} -o "$out/fallback/libleaf.dylib"

    bridge="$out/lib/bridge/libbridge.dylib"
    "$CC" -dynamiclib -install_name @rpath/libbridge.dylib \
      -I${lib.getDev zstd}/include ${./bridge.c} "$leaf" -o "$bridge"

    # The bridge imports @rpath/libleaf.dylib but only the executable supplies its run path.
    "$CC" ${./probe.c} "$bridge" -o "$out/bin/probe" \
      -Wl,-rpath,@executable_path/../lib/bridge \
      -Wl,-rpath,@loader_path/../private -Wl,-rpath,@loader_path/../fallback
  ''
