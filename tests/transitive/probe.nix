{ bridge, runCommandCC }:
runCommandCC "${bridge.name}-probe" { meta.mainProgram = "probe"; } ''
  mkdir -p "$out/bin"
  "$CC" ${./probe.c} -L${bridge}/lib -lbridge -o "$out/bin/probe"
''
