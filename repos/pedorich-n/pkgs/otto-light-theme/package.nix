{
  stdenvNoCC,
  fetchFromGitLab,
  lib,
}:
stdenvNoCC.mkDerivation {
  pname = "otto-light-theme";
  version = "unstable-2025-01-17";

  src = fetchFromGitLab {
    owner = "jomada";
    repo = "otto-light";
    # Upstream has no tags; update rev and hash manually.
    rev = "3ff655817ebccc2e4f27f66740235b84098a5644";
    hash = "sha256-rlFlmkS7gH9ekYBYWr/DEvr62cAv2s/7Qx3vsOUGso0=";
  };

  dontBuild = true;
  dontPatch = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/share/{plasma/desktoptheme,plasma/look-and-feel,color-schemes,aurorae/themes,konsole,Kvantum}

    cp -r "$src/Color-schemes/"*.colors $out/share/color-schemes/
    cp -r "$src/plasma/Otto-Light" $out/share/plasma/desktoptheme/
    cp -r "$src/look-and-feel/Otto-Light" $out/share/plasma/look-and-feel/
    cp -r "$src/aurorae/Otto-Light" $out/share/aurorae/themes/
    cp -r "$src/konsole/"*.colorscheme $out/share/konsole/
    cp -r "$src/Kvantum/Otto-Light" $out/share/Kvantum/

    runHook postInstall
  '';

  postInstall = ''
    substituteInPlace $out/share/Kvantum/Otto-Light/Otto-Light.kvconfig \
      --replace-fail 'transparent_dolphin_view=true' 'transparent_dolphin_view=false'
  '';

  meta = {
    description = "Otto Light theme for KDE Plasma";
    homepage = "https://gitlab.com/jomada/otto-light";
    license = lib.licenses.gpl3Plus;
    platforms = lib.platforms.linux;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
  };
}
