{
  lib,
  appimageTools,
  brotli,
  buildFHSEnv,
  fetchurl,
  gst_all_1,
  makeDesktopItem,
  runCommand,
  writeShellScript,
}:

let
  pname = "sunbird";
  version = "2.0.101321";
  loader = fetchurl {
    name = "libphoenix-2026.12.17.1810-f215d3acb.so";
    url = "https://web.archive.org/web/20261218101348id_/https://assets.sunbird.tools/plugins/libphoenix-linux-x86_64.so";
    hash = "sha256-+522ZpQjygPczH8j9DfSxpjMy0Q9ZmVwrRpW7wSUhlg=";
    curlOpts = "--compressed";
  };
  src = fetchurl {
    url = "https://stable.dl2.discordapp.net/distro/phoenix/stable/linux/x64/2.0.101321/full.distro";
    hash = "sha256-UMvHljG9H0JvAbd1MzwMLVeapOVlwifYu7X+OMYShXc=";
  };

  contents = runCommand "${pname}-phoenix-${version}" { nativeBuildInputs = [ brotli ]; } ''
    mkdir -p "$out"
    brotli -dc ${src} | tar -x -C "$out" --strip-components=1 files
  '';
  # discord-phoenix decodes video/audio through the system GStreamer, which
  # it dlopens at runtime. appimageTools.defaultFhsEnvArgs already brings in
  # gstreamer, gst-plugins-base and gst-plugins-ugly via multiPkgs; the rest
  # has to be provided here:
  #  - gst-libav: avdec_aac (AAC audio; without it videos play without sound)
  #  - gst-plugins-good: MP4/Matroska demuxers, souphttpsrc, aacparse for ADTS,
  #    VP8/VP9 software decoders, HLS, MP3/FLAC/Opus/Vorbis
  #  - gst-plugins-bad: VA-API/NVDEC/V4L2 hardware decoders, HLS/DASH/MSE,
  #    fdkaac, H.265 parser
  gstLibs = with gst_all_1; [
    gst-libav
    gst-plugins-good
    gst-plugins-bad
  ];
  desktopItem = makeDesktopItem {
    name = pname;
    desktopName = "Sunbird";
    exec = "sunbird %U";
    icon = pname;
    categories = [
      "Network"
      "InstantMessaging"
    ];
  };
in
buildFHSEnv (
  appimageTools.defaultFhsEnvArgs
  // {
    inherit pname version;

    runScript = writeShellScript "sunbird-launch" ''
      export LD_PRELOAD="${loader}''${LD_PRELOAD:+:$LD_PRELOAD}"
      exec ${contents}/bin/discord-phoenix "$@"
    '';

    targetPkgs = pkgs: (appimageTools.defaultFhsEnvArgs.targetPkgs pkgs) ++ gstLibs;

    extraInstallCommands = ''
      install -Dm644 ${desktopItem}/share/applications/sunbird.desktop $out/share/applications/sunbird.desktop
      # Discord's Linux full.distro for 2.0.1 shipped this Phoenix icon
      install -Dm644 ${./sunbird.png} "$out/share/icons/hicolor/256x256/apps/sunbird.png"
    '';

    passthru = {
      inherit loader src;
      updateScript = ./update.py;
    };

    meta = {
      sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
      description = "Discord Desktop Phoenix with the Sunbird plugin runtime";
      homepage = "https://sunbird.tools/";
      license = lib.licenses.unfree;
      platforms = [ "x86_64-linux" ];
      mainProgram = "sunbird";
      maintainers = with lib.maintainers; [
        gepbird
      ];
    };
  }
)
