{
  lib,
  appimageTools,
  fetchurl,
}: let
  pname = "mister-download-manager-bin";
  version = "0.6.0";

  src = fetchurl {
    url = "https://github.com/anefzaoui/misterdownloadmanager/releases/download/v${version}/MisterDownloadManager-${version}-linux-x86_64.AppImage";
    hash = "sha256-SIJHleXHPtejM5BRs9p0LIvnUfquF2yiTCRVolgF9p0=";
  };

  # Extract the AppImage contents so we can lift out the .desktop entry and
  # icons and rewire the Exec line to the wrapped binary.
  appimageContents = appimageTools.extract {inherit pname version src;};
in
  appimageTools.wrapType2 {
    inherit pname version src;

    extraInstallCommands = ''
      # The entry also registers magnet: links and .torrent files.
      install -Dm644 "${appimageContents}/misterdownloadmanager.desktop" \
        "$out/share/applications/misterdownloadmanager.desktop"
      substituteInPlace "$out/share/applications/misterdownloadmanager.desktop" \
        --replace-fail "Exec=misterdownloadmanager %U" "Exec=${pname} %U"

      install -Dm644 "${appimageContents}/usr/share/icons/hicolor/256x256/apps/misterdownloadmanager.png" \
        "$out/share/icons/hicolor/256x256/apps/misterdownloadmanager.png"
      install -Dm644 "${appimageContents}/usr/share/icons/hicolor/scalable/apps/misterdownloadmanager-symbolic.svg" \
        "$out/share/icons/hicolor/scalable/apps/misterdownloadmanager-symbolic.svg"
    '';

    # Libraries the binary dlopens at runtime: dbus for the tray icon,
    # Wayland/X11 and xkbcommon for windowing and keyboard input.
    extraPkgs = pkgs:
      with pkgs; [
        dbus
        libx11
        libxkbcommon
        wayland
      ];

    meta = with lib; {
      description = "Mister Download Manager - Rust download manager with HTTP, video and BitTorrent support";
      homepage = "https://github.com/anefzaoui/misterdownloadmanager";
      license = licenses.gpl3Only;
      sourceProvenance = with sourceTypes; [binaryNativeCode];
      platforms = ["x86_64-linux"];
      mainProgram = pname;
      maintainers = ["Ahmet Çetinkaya <contact@ahmetcetinkaya.me>"];
    };
  }
