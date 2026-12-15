{
  gitMinimal,
  fetchurl,
  systemd,
  python3,
  lib,
  gh,
}: let
  ver = lib.helper.read ./version.json;
in
  lib.helper.mkAppImage rec {
    pname = "nexus-launcher";
    inherit (ver) version;

    src = fetchurl (lib.helper.getSingle ver);

    desktopName = "Nexus Launcher";
    desktopId = "org.xodusgaming.nexus";
    exec = pname;
    icon = "org.xodusgaming.nexus";
    startupWMClass = "org.xodusgaming.nexus";
    categories = ["Game"];

    extraPkgs = [
      gitMinimal
      python3
      systemd
      gh
    ];

    multiArch = true;

    meta = {
      description = "Open-source Xbox-inspired launcher for Microsoft Store games on Linux";
      homepage = "https://github.com/domsvoboda/nexus-launcher";
      license = lib.licenses.mit;
      maintainers = with lib.maintainers; [Prinky];
      platforms = ["x86_64-linux"];
      mainProgram = pname;
      sourceProvenance = [lib.sourceTypes.binaryNativeCode];
    };
  }
