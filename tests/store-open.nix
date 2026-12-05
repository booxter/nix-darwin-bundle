{
  bundle,
  cctools,
  llvmPackages,
  runCommand,
  runCommandCC,
  writeTextDir,
}:
let
  data = writeTextDir "share/message.txt" "original";
  message = "${data}/share/message.txt";
  compileProbe = ''"$CC" '-DMESSAGE_PATH="${message}"' ${./store-open.c} -o "$out/bin/probe"'';
  makeProbe =
    name: build:
    runCommandCC name { meta.mainProgram = "probe"; } ''
      mkdir -p "$out/bin"
      ${build}
    '';

  check =
    probe:
    runCommand "${probe.name}-relocation" { } ''
      cp -R ${bundle probe} "moved bundle"
      root="$PWD/moved bundle"
      chmod u+w "$root${message}"
      printf relocated > "$root${message}"

      mkdir elsewhere
      cd elsewhere
      actual=$(env -i "$root/bin/probe")
      if [[ "$actual" != relocated ]]; then
        echo "Expected the bundled file, read '$actual'" >&2
        exit 1
      fi
      touch "$out"
    '';
in
{
  store-open = check (makeProbe "store-open-probe" compileProbe);
  compact-header = check (
    makeProbe "compact-header-probe" ''
      ${compileProbe} -fuse-ld=${llvmPackages.lld}/bin/ld64.lld -Wl,-headerpad,0x20

      # The 64-bit Mach-O header is 32 bytes, followed by the load commands.
      # Verify the linker left at most 32 bytes before the probe's first section.
      ${cctools}/bin/otool -hl "$out/bin/probe" | awk '
        /sizeofcmds/ { getline; commandsEnd = 32 + $(NF-1) }
        $1 == "offset" && !firstSection { firstSection = $2 }
        END {
          padding = firstSection - commandsEnd
          if (!commandsEnd || !firstSection || padding < 0 || padding > 32) {
            print "Expected a compact Mach-O header, got", padding, "bytes of padding" > "/dev/stderr"
            exit 1
          }
        }
      '
    ''
  );
}
