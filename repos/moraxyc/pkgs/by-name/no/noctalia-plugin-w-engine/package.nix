{
  lib,
  stdenvNoCC,
  linux-wallpaperengine,
  util-linux,
  procps,
  ffmpeg-headless,
  ffmpegSupport ? true,

  sources,
  source ? sources.noctalia-plugin-w-engine,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  inherit (source) pname version src;

  dontConfigure = true;
  dontBuild = true;

  postPatch = ''
    substituteInPlace w-engine/start.luau \
      --replace-fail '"setsid linux-wallpaperengine "' '"${lib.getExe' util-linux "setsid"} ${lib.getExe linux-wallpaperengine} "' \
      --replace-fail '"pkill linux-wallpaper ' '"${lib.getExe' procps "pkill"} linux-wallpaper ' \
      --replace-fail 'pkill -KILL linux-wallpaper ' '${lib.getExe' procps "pkill"} -KILL linux-wallpaper '
  ''
  + lib.optionalString ffmpegSupport ''
    substituteInPlace w-engine/start.luau \
      --replace-fail 'noctalia.commandExists("ffmpeg")' 'noctalia.commandExists("${lib.getExe ffmpeg-headless}")' \
      --replace-fail '"ffmpeg -y ' '"${lib.getExe ffmpeg-headless} -y '
    substituteInPlace w-engine/w-engine-panel.luau \
      --replace-fail 'noctalia.commandExists("ffmpeg")' 'noctalia.commandExists("${lib.getExe ffmpeg-headless}")' \
      --replace-fail '&& ffmpeg -y ' '&& ${lib.getExe ffmpeg-headless} -y '
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p $out/share/noctalia/plugins/w-engine
    cp -r w-engine/. $out/share/noctalia/plugins/w-engine/

    runHook postInstall
  '';

  meta = {
    description = "Noctalia v5 plugin for applying Wallpaper Engine wallpapers from Steam Workshop";
    homepage = "https://github.com/noctalia-dev/community-plugins/tree/main/w-engine";
    license = lib.licenses.mit;
    inherit (linux-wallpaperengine.meta) platforms;
    maintainers = with lib.maintainers; [ moraxyc ];
  };
})
