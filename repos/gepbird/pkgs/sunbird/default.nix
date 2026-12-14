{
  lib,
  appimageTools,
  brotli,
  buildFHSEnv,
  fetchurl,
  makeDesktopItem,
  runCommand,
  writeShellScript,
}:

let
  pname = "sunbird";
  version = "2.0.101321";
  loader = fetchurl {
    name = "libphoenix-2026.12.14.2141-30a86732d.so";
    url = "https://web.archive.org/web/20261214232034id_/https://assets.sunbird.tools/plugins/libphoenix-linux-x86_64.so";
    hash = "sha256-JOLOI7seMubPAR/qMV3VPNwwUDLC2p9RCI6OX+AjfJQ=";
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
