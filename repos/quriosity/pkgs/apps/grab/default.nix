

{ lib, appimageTools, fetchurl, makeDesktopItem, nix-update-script }:

let
  pname = "grab";
  version = "1.1.10";

  src = fetchurl {
    url = "https://github.com/citruzss-sketch/grab-releases/releases/download/v${version}/grab-linux.AppImage";
    hash = "sha256-9LVDouGlWJ6tDLyAZzNleadrYCJGkakAy9RY8gF+5iY=";
  };

  appimageContents = appimageTools.extract {
    inherit pname version src;
  };

  desktopItem = makeDesktopItem {
    name = pname;
    exec = "${pname} --no-sandbox %U";
    icon = pname;
    desktopName = "Grab";
    comment = "Your music library, built with telegram and electron.";
    categories = [ "" ];
    startupNotify = true;
    startupWMClass = "grab";
  };
in
appimageTools.wrapType2 {
  inherit pname version src;

  extraInstallCommands = ''
    install -m 444 -D ${desktopItem}/share/applications/${pname}.desktop \
      $out/share/applications/${pname}.desktop

    install -m 444 -D ${appimageContents}/usr/share/icons/hicolor/1024x1024/apps/grab.png \
      $out/share/icons/hicolor/1024x1024/apps/${pname}.png
  '';

  passthru.updateScript = nix-update-script { };

  meta = with lib; {
    description = "Music player built on top of telegram and powered by electron.";
    homepage = "https://github.com/citruzss-sketch/grab";
    license = licenses.unfree;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "grab";
  };
}