{
  lib,
  callPackage,
  stdenvNoCC,
}:

let
  sources = callPackage ../../_sources/generated.nix { };
in
stdenvNoCC.mkDerivation {
  pname = "yazi-everforest-medium";
  inherit (sources.yazi-everforest-medium) version src;

  dontConfigure = true;
  dontBuild = true;

  # 直接以仓库根目录作为 flavor 目录，便于在 yazi 中通过
  # flavors = { everforest-medium = pkgs.nur.repos.Lhcfl.yazi-everforest-medium; };
  # 或在 $YAZI_CONFIG_HOME/flavors/everforest-medium.yazi 软链接使用。
  installPhase = ''
    runHook preInstall
    mkdir -p "$out"
    cp -r . "$out"
    runHook postInstall
  '';

  meta = {
    description = "Everforest Medium theme for Yazi";
    homepage = "https://github.com/Chromium-3-Oxide/everforest-medium.yazi";
    license = lib.licenses.mit;
    platforms = lib.platforms.all;
  };
}
