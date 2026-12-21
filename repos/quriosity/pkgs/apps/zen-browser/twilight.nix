{ lib, appimageTools, fetchurl, makeDesktopItem, writeScript }:

let
  pname = "zen-browser-twilight";
  version = "1.28t";

  src = fetchurl {
    url = "https://github.com/zen-browser/desktop/releases/download/twilight-1/zen-x86_64.AppImage";
    hash = "sha256-zGdR5d34cjaUDL9l9ZFprnqTY9erSh+SfHLqNy0CNYo=";
  };

  appimageContents = appimageTools.extract {
    inherit pname version src;
  };

  desktopItem = makeDesktopItem {
    name = pname;
    exec = "${pname} %u";
    icon = pname;
    desktopName = "Zen Browser Twilight";
    genericName = "Web Browser";
    categories = [ "Network" "WebBrowser" ];
    startupWMClass = "zen";
    mimeTypes = [
      "text/html"
      "text/xml"
      "application/xhtml+xml"
      "application/vnd.mozilla.xul+xml"
      "x-scheme-handler/http"
      "x-scheme-handler/https"
    ];
  };
in
appimageTools.wrapType2 {
  inherit pname version src;

  extraInstallCommands = ''
     install -m 444 -D ${desktopItem}/share/applications/*.desktop $out/share/applications/${pname}.desktop
     install -m 444 -D ${appimageContents}/zen.png $out/share/icons/hicolor/512x512/apps/${pname}.png

     substituteInPlace $out/share/applications/${pname}.desktop \
       --replace-fail "Exec=${pname} %u" "Exec=$out/bin/${pname} %u"
   '';

  passthru.updateScript = writeScript "update-zen-twilight" ''
    #!/usr/bin/env nix-shell
    #!nix-shell -i bash -p curl jq common-updater-scripts
    set -euo pipefail

    version="$(
      curl -fsSL --retry 3 \
        https://api.github.com/repos/zen-browser/desktop/releases/tags/twilight-1 |
        jq -er '.name | capture("^Twilight build - (?<version>[0-9]+[.][0-9]+([.][0-9]+)?t) ").version'
    )"

    update-source-version zen-twilight "$version" --source-key=src
  '';

  meta = with lib; {
    description = "a twilight build of Zen Browser";
    homepage = "https://zen-browser.app/";
    license = licenses.mpl20;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "zen-browser-twilight";
  };
}
