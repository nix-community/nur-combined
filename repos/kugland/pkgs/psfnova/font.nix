# A single font file: a preset with more charsets and characters.
{
  lib,
  runCommand,
  psfnova,
  size ? "8x16",
  preset ? "cp437",
  charsets ? [ ],
  characters ? [ ],
}:
runCommand "psfnova-${preset}-${size}.psfu"
  {
    nativeBuildInputs = [ psfnova.python ];
    inherit (psfnova) meta;
  }
  ''
    PYTHONPATH=${psfnova.src} python -X utf8 ${./build.py} \
      --preset ${lib.escapeShellArg preset} --size ${size} --output "$out" \
      --charsets ${lib.escapeShellArgs charsets} \
      ${lib.escapeShellArgs (map (c: "--character=${c}") characters)}
  ''
