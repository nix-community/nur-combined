{
  stdenvNoCC,
  fetchFromGitLab,
  lib,
}:
stdenvNoCC.mkDerivation {
  pname = "otto-theme";
  version = "unstable-2025-01-17";

  src = fetchFromGitLab {
    owner = "jomada";
    repo = "otto";
    # Upstream has no tags; update rev and hash manually.
    rev = "55a8dc6e2de4b7b2c8c171b4a36e87b71104da21";
    hash = "sha256-58Aqiu/umLmedGldZJMWEkk/5bs05Pl4+rrKfAs4lyA=";
  };

  dontBuild = true;
  dontPatch = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/share/{plasma/desktoptheme,plasma/look-and-feel,color-schemes,aurorae/themes,konsole,Kvantum}

    cp -r "$src/color-schemes/"*.colors $out/share/color-schemes/
    cp -r "$src/Otto/" $out/share/plasma/desktoptheme/
    cp -r "$src/look-and-feel/Otto" $out/share/plasma/look-and-feel/
    cp -r "$src/aurorae/Otto" $out/share/aurorae/themes/
    cp -r "$src/konsole/"*.colorscheme $out/share/konsole/
    cp -r "$src/kvantum/Otto" $out/share/Kvantum/

    runHook postInstall
  '';

  postInstall = ''
    substituteInPlace $out/share/Kvantum/Otto/Otto.kvconfig \
      --replace-fail 'transparent_dolphin_view=true' 'transparent_dolphin_view=false'
  '';

  meta = {
    description = "Otto theme for KDE Plasma";
    homepage = "https://gitlab.com/jomada/otto";
    license = lib.licenses.gpl3Plus;
    platforms = lib.platforms.linux;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
  };
}
