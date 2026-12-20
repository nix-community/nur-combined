{
  lib,
  python3,
  runCommand,
  uvtools,
}:
let
  # PrusaSlicer only re-installs the bundle when this increases.
  version = "1.0.0";
in
runCommand "prusa-slicer-uvtools-profiles-${version}"
  {
    nativeBuildInputs = [ python3 ];
    passthru = { inherit version; };
    meta = {
      description = "PrusaSlicer configuration source with UVtools resin printers and Elegoo resin settings";
      maintainers = with lib.maintainers; [ shelvacu ];
    };
  }
  ''
    python3 -I ${./generate.py} ${uvtools.src}/PrusaSlicer ${./elegoo-resin-settings.csv} ${version} gen
    install -Dm644 gen/uvtools-sla.zip $out/share/PrusaSlicer/uvtools-sla.zip
    install -Dm644 gen/UVtoolsSLA.ini $out/share/PrusaSlicer/UVtoolsSLA.ini
  ''
