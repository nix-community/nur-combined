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
  version = "0.1.0.2498";
  loader = fetchurl {
    name = "libphoenix-2026.12.06.1934-bb475f2.so";
    url = "https://web.archive.org/web/20261207073116id_/https://assets.sunbird.tools/plugins/libphoenix-linux-x86_64.so";
    hash = "sha256-xrIduk+gqPh0RCRXfKLiDgXAGyudNviI+vD7G2K6QbA=";
    curlOpts = "--compressed";
  };
  src = fetchurl {
    url = "https://development.dl2.discordapp.net/distro/phoenix/development/linux/x64/2.0.1/full.distro";
    hash = "sha256-HBLOjhvHxbapC8wt4s+F9R3gOUfHZTjxF+Q3zo+lI9c=";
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
      install -Dm644 ${contents}/share/icons/hicolor/256x256/apps/com.discord.libdiscord.png \
        $out/share/icons/hicolor/256x256/apps/sunbird.png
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
