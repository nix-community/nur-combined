{
  lib,
  fetchurlAria2,
  runCommandLocal,
  unar,
  findutils,
}:

let
  archive = fetchurlAria2 {
    name = "Gran-Turismo-4-NTSC.rar";
    url = "https://archive.org/download/gran-turismo-4-ntsc/Gran%20Turismo%204%20-%20PS2%20%28NTSC%20-%20USA%29/Gran%20Turismo%204%20%28NTSC%29.rar";
    hash = "sha256-2pQo59Dh0lifYfKDH6zvEmB0lS9fESQfb6Vq1V+BP8Q=";
  };
in
runCommandLocal "Gran-Turismo-4-NTSC.iso"
  {
    nativeBuildInputs = [
      findutils
      unar
    ];
    meta = {
      description = "Gran Turismo 4 NTSC disc image extracted from its archive";
      license = lib.licenses.unfree;
      # gt4-revisited uses this as its default game on macOS too.
      platforms = lib.platforms.linux ++ [ "aarch64-darwin" ];
    };
  }
  ''
    extractDir="$TMPDIR/gt4"
    mkdir -p "$extractDir"
    unar -q -f -o "$extractDir" ${lib.escapeShellArg (toString archive)}
    iso="$(find "$extractDir" -type f -iname '*.iso' -print -quit)"
    if [ -z "$iso" ]; then
      echo "gt4: archive contains no ISO image" >&2
      exit 1
    fi
    cp "$iso" "$out"
  ''
