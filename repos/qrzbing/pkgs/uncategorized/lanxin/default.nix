{
  lib,
  stdenv,
  fetchurl,
  dpkg,
  autoPatchelfHook,
  makeWrapper,
  qt5,
  copyDesktopItems,
  makeDesktopItem,
  zlib,
  dbus,
  cups,
  at-spi2-core,
  libkrb5,
  libdrm,
  alsa-lib,
  libpulseaudio,
  systemd,
  libglvnd,
  mesa,
  fcitx5-gtk,
  gtk2,
  gtk3,
  gdk-pixbuf,
  cairo,
  pango,
  nss,
  nspr,
  libX11,
  libXtst,
  libxshmfence,
  libXScrnSaver,
  libXcomposite,
  libXdamage,
  libXext,
  libXfixes,
  libXrandr,
  libxcb,
  mtdev,
  libinput,
  gst_all_1,
  dbus-glib,
  faad2,
  openal,
}:

let
  version = "9.10.0.113166";

  src = fetchurl {
    url = "https://cdn-lxs3.b.qianxin.com/lxpmcpublic/5fb7c35e-cbd1-4e26-8d65-80cdd39da5f4.deb";
    hash = "sha256-aa56XYwp/leJUIq2JHLDFLoSAjQZ/yRdUrR+rq5fpHc=";
  };

  # Bundle the GTK2 Fcitx5 IM module directly so Lanxin's GTK2 CEF UI never
  # falls back to XIM (which drops/splits preedit characters) even when
  # Home Manager skips generating gtk2-immodule.cache due to gtk2.meta.broken.
  fcitx5Gtk2 = fcitx5-gtk.override { withGTK2 = true; };
in
stdenv.mkDerivation {
  pname = "lanxin";
  inherit version src;

  dontWrapQtApps = true;

  buildInputs = [
    zlib
    dbus
    cups
    at-spi2-core
    libkrb5
    libdrm
    alsa-lib
    libpulseaudio
    systemd
    libglvnd
    mesa
    gtk2
    gtk3
    gdk-pixbuf
    cairo
    pango
    nss
    nspr
    libX11
    libXtst
    libxshmfence
    libXScrnSaver
    libXcomposite
    libXdamage
    libXext
    libXfixes
    libXrandr
    libxcb
    qt5.qtmultimedia
    qt5.qtbase
    qt5.qtwayland
    gst_all_1.gstreamer
    gst_all_1.gst-plugins-base
    gst_all_1.gst-plugins-bad
    mtdev
    libinput

    dbus-glib
    faad2
    openal
  ];

  nativeBuildInputs = [
    dpkg
    autoPatchelfHook
    makeWrapper
    copyDesktopItems
  ];

  unpackPhase = "dpkg-deb -x $src .";

  installPhase = ''
    runHook preInstall

    mkdir -p $out/opt/lanxin
    cp -r opt/apps/cn.lanxin/files/. $out/opt/lanxin/

    # These optional Qt image format plugins require the obsolete, unpatched
    # libtiff.so.5 and libjasper.so.1 shipped by old Ubuntu releases.  The
    # common PNG, JPEG, SVG and WebP plugins remain available.
    rm -f \
      $out/opt/lanxin/bin/plugins/imageformats/libqtiff.so \
      $out/opt/lanxin/bin/plugins/imageformats/libqjp2.so

    # EGLFS, LinuxFB, VNC and WebGL are embedded-device/server backends.  They
    # also mix Lanxin's bundled Qt/libstdc++/libudev with Nixpkgs Qt, which
    # causes symbol-version errors.  Keep the desktop XCB and Wayland backends.
    rm -f \
      $out/opt/lanxin/bin/{,Yealink/ylsdk/bin/}plugins/platforms/{libqeglfs.so,libqlinuxfb.so,libqminimalegl.so,libqvnc.so,libqwebgl.so}

    mkdir -p $out/share/icons/hicolor
    cp -r opt/apps/cn.lanxin/entries/icons/hicolor/. $out/share/icons/hicolor/

    if [ -d "opt/apps/cn.lanxin/entries/icons/scalable" ]; then
      cp -r opt/apps/cn.lanxin/entries/icons/scalable $out/share/icons/hicolor/
    fi

    runHook postInstall
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "cn.lanxin";
      desktopName = "Lanxin";
      exec = "lanxin %U";
      terminal = false;
      icon = "cn.lanxin";
      startupWMClass = "cn.lanxin";
      comment = "Lanxin Instant Messenger";
      mimeTypes = [
        "x-scheme-handler/lanxinplus"
        "x-scheme-handler/cn.lanxin"
      ];
      categories = [
        "Network"
        "InstantMessaging"
        "Chat"
      ];
      extraConfig = {
        "Name[zh_CN]" = "蓝信";
        "Comment[zh_CN]" = "蓝信-安全数智化工作平台";
      };
    })
  ];

  postFixup = ''
    GTK_PATH="${fcitx5Gtk2}/lib/gtk-2.0" \
      ${lib.getExe' gtk2.dev "gtk-query-immodules-2.0"} \
      > "$out/opt/lanxin/immodules.cache"

    wrapProgram $out/opt/lanxin/bin/lanxin \
      --set GTK_IM_MODULE fcitx \
      --set GTK_IM_MODULE_FILE "$out/opt/lanxin/immodules.cache" \
      --prefix LD_LIBRARY_PATH : "${
        lib.makeLibraryPath [
          systemd
          libglvnd
          mesa
        ]
      }"

    mkdir -p $out/bin
    ln -s $out/opt/lanxin/bin/lanxin $out/bin/lanxin
  '';

  meta = with lib; {
    description = "Lanxin Instant Messenger";
    homepage = "https://www.lanxin.cn/";
    license = licenses.unfree;
    sourceProvenance = [ sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "lanxin";
    maintainers = with maintainers; [ qrzbing ];
  };
}
