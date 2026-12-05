{
  lib,
  stdenv,
  fetchurl,
  dpkg,
  asar,
  patchelfUnstable,
  makeWrapper,
  makeDesktopItem,
  copyDesktopItems,
  wrapGAppsHook3,
  electron_22,
  gtkmm2,
  gtk2,
  glibmm_2_4,
  atkmm,
  cairomm_1_0,
  pangomm_1_4,
  libsigcxx_2_0,
  atk,
  fontconfig,
  freetype,
  dbus,
  glib,
  gtk3,
  pango,
  cairo,
  gdk-pixbuf,
  libX11,
  libXfixes,
  libXrandr,
  libXt,
  libxtst,
  libappindicator,
  libdbusmenu,
  libdbusmenu-gtk3,
}:
let
  # Dependencies of Baidu's native libraries and tray integration. Electron's
  # own dependencies come from electron_22's RPATH and are not repeated here.
  libraries = [
    stdenv.cc.cc
    gtkmm2
    gtk2
    glibmm_2_4
    atkmm
    cairomm_1_0
    pangomm_1_4
    libsigcxx_2_0
    atk
    fontconfig
    freetype
    dbus
    glib
    pango
    cairo
    gdk-pixbuf
    libX11
    libXfixes
    libXrandr
    libXt
    libxtst
    libappindicator
    libdbusmenu
    libdbusmenu-gtk3
  ];
  libPath = lib.makeLibraryPath libraries;
in
stdenv.mkDerivation (finalAttrs: {
  pname = "baidunetdisk";
  version = "8.10.5";

  src = fetchurl {
    url = "http://wppkg.baidupcs.com/issue/netdisk/Linuxguanjia/${finalAttrs.version}/baidunetdisk_${finalAttrs.version}_amd64.deb";
    hash = "sha256-h+6aVUyLoMDv1NRw0aR4/Vx5nE6KecIWJntGAv5yuyc=";
  };

  nativeBuildInputs = [
    dpkg
    asar
    # --clear-execstack is only available in patchelf 0.18+.
    patchelfUnstable
    makeWrapper
    copyDesktopItems
    wrapGAppsHook3
  ];

  buildInputs = [ gtk3 ];

  dontBuild = true;
  dontFixup = true;
  dontWrapGApps = true;

  unpackPhase = "dpkg-deb -x $src .";

  installPhase = ''
    runHook preInstall

    mkdir -p $out/opt/baidunetdisk
    cp -a opt/baidunetdisk/resources $out/opt/baidunetdisk/
    # Remove node-gyp's accidentally bundled build-time Python executables.
    rm -rf $out/opt/baidunetdisk/resources/app.asar.unpacked/node_modules/{windows-notification-state,macos-notification-state,windows-quiet-hours}/build/node_gyp_bins

    for f in \
      libbnusdk.so libbrowserengine.so libdls.so libkernel.so \
      libminosagent.so libplayer.so libupdateagent.so \
      netdisk_service baidunetdiskhost; do
      cp -a opt/baidunetdisk/$f $out/opt/baidunetdisk/
    done

    install -Dm644 ${./baidunetdisk-main.js} $out/opt/baidunetdisk/baidunetdisk-main.js

    # Baidu's bundled koffi addon carries an executable stack, which is
    # rejected on hardened systems. Use a cleared copy and let the launcher
    # map the app.asar path to it.
    asar extract-file opt/baidunetdisk/resources/app.asar \
      node_modules/koffi/build/koffi/linux_x64/koffi.node
    install -Dm644 koffi.node $out/opt/baidunetdisk/koffi.node
    patchelf --clear-execstack $out/opt/baidunetdisk/koffi.node

    mkdir -p $out/share
    cp -a usr/share/icons $out/share/

    makeShellWrapper "${electron_22}/bin/electron" "$out/bin/baidunetdisk" \
      --set ELECTRON_FORCE_IS_PACKAGED 1 \
      --prefix LD_LIBRARY_PATH : "$out/opt/baidunetdisk:${libPath}" \
      --add-flags "--no-sandbox" \
      --add-flags "\''${NIXOS_OZONE_WL:+\''${WAYLAND_DISPLAY:+--ozone-platform-hint=auto --enable-features=WaylandWindowDecorations --enable-wayland-ime=true}}" \
      --add-flags "$out/opt/baidunetdisk/baidunetdisk-main.js" \
      "''${gappsWrapperArgs[@]}"

    runHook postInstall
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "baidunetdisk";
      desktopName = "Baidu Netdisk";
      exec = "baidunetdisk %U";
      terminal = false;
      icon = "baidunetdisk";
      startupWMClass = "baidunetdisk";
      comment = "Baidu Netdisk";
      mimeTypes = [ "x-scheme-handler/baiduyunguanjia" ];
      categories = [ "Network" ];
      extraConfig = {
        "Name[zh_CN]" = "百度网盘";
        "Name[zh_TW]" = "百度網盤";
        "Comment[zh_CN]" = "百度网盘";
        "Comment[zh_TW]" = "百度網盤";
      };
    })
  ];

  meta = {
    description = "Baidu Netdisk";
    homepage = "https://pan.baidu.com/";
    platforms = [ "x86_64-linux" ];
    license = lib.licenses.unfreeRedistributable;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    mainProgram = "baidunetdisk";
  };
})
