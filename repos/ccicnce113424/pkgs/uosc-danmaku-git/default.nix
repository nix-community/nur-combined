{
  sources,
  version,
  lib,
  runCommand,
}:
runCommand "${sources.pname}-${version}"
  {
    inherit (sources) src;

    passthru = {
      scriptName = "uosc_danmaku";
    };

    meta = {
      description = "Load DanDanPlay danmaku in MPV player";
      homepage = "https://github.com/Tony15246/uosc_danmaku";
      license = lib.licenses.mit;
      maintainers = with lib.maintainers; [
        puiyq
        ccicnce113424
      ];
    };
  }
  ''
    install -Dm644 "$src/main.lua" $out/share/mpv/scripts/uosc_danmaku/main.lua
    cp -r "$src"/{modules,apis,dicts,sites} $out/share/mpv/scripts/uosc_danmaku/
  ''
