{
  lib,
  appimageTools,
  fetchurl,
  glib-networking,
  libepoxy,
  libsoup_3,
  mpv-unwrapped,
  webkitgtk_4_1,
}:

let
  pname = "pililocal";
  source = import ./sources/x86_64-linux.nix;
  src = fetchurl {
    inherit (source) url hash;
  };
  contents = appimageTools.extract {
    inherit pname src;
    inherit (source) version;
  };
in
appimageTools.wrapType2 {
  inherit pname src;
  inherit (source) version;

  extraPkgs = _: [
    glib-networking
    libepoxy
    libsoup_3
    mpv-unwrapped
    webkitgtk_4_1
  ];

  extraInstallCommands = ''
    desktopFile="$(find ${contents} -path '*/share/applications/*.desktop' -print -quit)"
    if [ -n "$desktopFile" ]; then
      install -Dm444 "$desktopFile" "$out/share/applications/pililocal.desktop"
      sed -i \
        -e 's|^Exec=.*|Exec=pililocal %u|' \
        -e 's|^Icon=.*|Icon=pililocal|' \
        -e 's|^Name=.*|Name=PiliLocal|' \
        "$out/share/applications/pililocal.desktop"
    fi

    iconFile="$(find ${contents} -path '*/share/icons/hicolor/512x512/apps/*.png' -print -quit)"
    if [ -n "$iconFile" ]; then
      install -Dm444 "$iconFile" "$out/share/icons/hicolor/512x512/apps/pililocal.png"
    fi
  '';

  meta = {
    description = "Local-mode fork of PiliPlus, a third-party Bilibili client built with Flutter";
    homepage = "https://github.com/Lantichr/PiliLocal";
    changelog = "https://github.com/Lantichr/PiliLocal/releases/tag/${source.version}";
    license = lib.licenses.gpl3Only;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "pililocal";
    platforms = [ "x86_64-linux" ];
  };
}
