{
  lib,
  stdenvNoCC,
  source,
}:

stdenvNoCC.mkDerivation {
  inherit (source) pname version src;

  dontBuild = true;

  installPhase = ''
    runHook preInstall
    mkdir -p "$out"
    cp -r . "$out/"
    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    test -f "$out/theme.txt"
    test -f "$out/background.png"
    runHook postInstallCheck
  '';

  meta = {
    description = "Honkai: Star Rail Firefly (CN) GRUB2 theme";
    homepage = "https://github.com/voidlhf/StarRailGrubThemes";
    license = lib.licenses.gpl3Only;
    platforms = lib.platforms.linux;
  };
}
