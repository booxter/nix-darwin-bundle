{
  bundle,
  groff,
  runCommand,
}:
let
  archive = runCommand "groff-bundle.tar.gz" { allowedReferences = [ ]; } ''
    tar -C ${bundle groff} -czf "$out" .
  '';
  # The sandbox needs the name for the negative control. Giving it the
  # derivation as an input would also grant it access to the original files.
  original = builtins.unsafeDiscardStringContext groff.outPath;
in
runCommand "groff-relocation" { } ''
  root="$(pwd -P)/moved bundle"
  mkdir "$root" elsewhere
  tar -xf ${archive} -C "$root"
  cd elsewhere

  data=share/groff/${groff.version}
  for file in bin/groff bin/troff bin/grotty "$data/tmac/an.tmac" "$data/font/devascii/DESC"; do
    [[ -r "$root${original}/$file" ]]
    if [[ -r "${original}/$file" ]]; then
      echo "Original groff file is accessible: ${original}/$file" >&2
      exit 1
    fi
  done
  for tool in groff troff grotty; do
    if "${original}/bin/$tool" --version >/dev/null 2>&1; then
      echo "Original $tool is executable" >&2
      exit 1
    fi
  done

  env -i PATH="$PWD" LC_ALL=C "$root/bin/groff" -Tascii -man -P-c -P-b -P-u > page <<'MAN'
  .TH BUNDLECHECK 1
  .SH NAME
  bundlecheck runs from its new directory.
  MAN
  grep -Fq 'BUNDLECHECK(1)' page
  grep -Fxq 'NAME' page
  grep -Fq 'bundlecheck runs from its new directory.' page
  touch "$out"
''
