{
  bintools,
  fetchurl,
  lib,
  makeWrapper,
  patchelf,
  stdenvNoCC,
  testers,
  zstd,

  # Linked dynamic libraries
  alsa-lib,
  at-spi2-atk,
  at-spi2-core,
  atk,
  bzip2,
  cairo,
  coreutils,
  cups,
  curl,
  dbus,
  expat,
  flac,
  fontconfig,
  freetype,
  gcc-unwrapped,
  gdk-pixbuf,
  glib,
  harfbuzz,
  icu,
  libcap,
  libdrm,
  liberation_ttf,
  libexif,
  libglvnd,
  libkrb5,
  libopus,
  libpng,
  libx11,
  libxcb,
  libxcomposite,
  libxcursor,
  libxdamage,
  libxext,
  libxfixes,
  libxi,
  libxkbcommon,
  libxrandr,
  libxrender,
  libxscrnsaver,
  libxshmfence,
  libxtst,
  libgbm,
  nspr,
  nss,
  pango,
  pciutils,
  pipewire,
  snappy,
  speechd-minimal,
  systemdLibs,
  util-linux,
  vulkan-loader,
  wayland,
  wget,

  # Loaded at runtime.
  libpulseaudio,
  pulseSupport ? true,
  libva,
  libvaSupport ? true,

  # libqt6_shim.so (dlopened by Chromium for the Qt theme) needs this.
  qt6,

  addDriverRunpath,

  # Needed for XDG_ICON_DIRS / GSETTINGS_SCHEMAS_PATH in the wrapper.
  adwaita-icon-theme,
  gsettings-desktop-schemas,
  gtk3,
  gtk4,

  xdg-utils,

  # Command line arguments which are always set, e.g. "--disable-gpu".
  commandLineArgs ? "",
}:

let
  opusWithCustomModes = libopus.override { withCustomModes = true; };

  deps = [
    alsa-lib
    at-spi2-atk
    at-spi2-core
    atk
    bzip2
    cairo
    coreutils
    cups
    curl # opera_autoupdate's DT_NEEDED libcurl.so.4
    dbus
    expat
    flac
    fontconfig
    freetype
    gcc-unwrapped.lib
    gdk-pixbuf
    glib
    harfbuzz
    icu
    libcap
    libdrm
    liberation_ttf
    libexif
    libglvnd
    libkrb5
    libpng
    libx11
    libxcb
    libxcomposite
    libxcursor
    libxdamage
    libxext
    libxfixes
    libxi
    libxkbcommon
    libxrandr
    libxrender
    libxscrnsaver
    libxshmfence
    libxtst
    libgbm
    nspr
    nss
    opusWithCustomModes
    pango
    pciutils
    pipewire
    qt6.qtbase
    snappy
    speechd-minimal
    systemdLibs
    util-linux
    vulkan-loader
    wayland
    wget
    xdg-utils
  ]
  ++ lib.optional pulseSupport libpulseaudio
  ++ lib.optional libvaSupport libva
  ++ [
    gtk3
    gtk4
  ];
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "opera";
  version = "142.0.6098.32";

  src = fetchurl {
    url = "https://download3.operacdn.com/ftp/pub/opera/desktop/${finalAttrs.version}/linux/opera-stable_${finalAttrs.version}_amd64.deb";
    hash = "sha256-iMk4up/KWu69EARy3ueXW14eHm1COkqW7RCXutftj1U=";
  };

  # With strictDeps on, some shebangs were not being patched correctly
  # ie, scripts under $out/lib/opera-stable (same caveat as google-chrome).
  strictDeps = false;

  nativeBuildInputs = [
    makeWrapper
    patchelf
    zstd
  ];

  buildInputs = [
    # needed for XDG_ICON_DIRS
    adwaita-icon-theme
    glib
    gtk3
    gtk4
    # needed for GSETTINGS_SCHEMAS_PATH
    gsettings-desktop-schemas
  ];

  unpackPhase = ''
    runHook preUnpack
    ${lib.getExe' bintools "ar"} x $src
    tar --zstd -xf data.tar.zst
    runHook postUnpack
  '';

  # $ORIGIN first: the binary locates its bundled libraries (libffmpeg.so,
  # libEGL.so, ...) next to itself through it
  rpath = "$ORIGIN:" + lib.makeLibraryPath deps + ":" + lib.makeSearchPathOutput "lib" "lib64" deps;
  binpath = lib.makeBinPath deps;

  installPhase = ''
    runHook preInstall

    libexec=$out/lib/opera-stable
    exe=$out/bin/opera

    mkdir -p $out/bin $out/lib $out/share
    cp -v -a usr/lib/x86_64-linux-gnu/opera-stable $out/lib/
    cp -v -a usr/share/* $out/share

    # replace bundled vulkan-loader with the NixOS one (ICD discovery)
    rm -v $libexec/libvulkan.so.1
    ln -v -s -t "$libexec" "${lib.getLib vulkan-loader}/lib/libvulkan.so.1"

    # Qt5 shim cannot load without Qt5; Chromium falls back to libqt6_shim.so
    rm -v $libexec/libqt5_shim.so

    makeWrapper "$libexec/opera" "$exe" \
      --prefix LD_LIBRARY_PATH : "$rpath:$libexec" \
      --prefix PATH            : "$binpath" \
      --prefix XDG_DATA_DIRS   : "$XDG_ICON_DIRS:$GSETTINGS_SCHEMAS_PATH:${addDriverRunpath.driverLink}/share" \
      --add-flags "\''${NIXOS_OZONE_WL:+\''${WAYLAND_DISPLAY:+--ozone-platform-hint=auto --enable-features=WaylandWindowDecorations --enable-wayland-ime=true}}" \
      --add-flags ${lib.escapeShellArg commandLineArgs}

    for elf in opera opera_sandbox chrome_crashpad_handler opera_autoupdate opera_crashreporter; do
      patchelf --set-rpath "$rpath" --set-interpreter ${bintools.dynamicLinker} $libexec/$elf
    done
    # dlopened Qt6 shim: no interpreter, but it does need the rpath
    patchelf --set-rpath "$rpath" $libexec/libqt6_shim.so

    runHook postInstall
  '';

  passthru = {
    updateScript = ./update.sh;
    tests.version = testers.testVersion { package = finalAttrs.finalPackage; };
  };

  meta = {
    description = "Fast and secure web browser";
    homepage = "https://www.opera.com/";
    license = lib.licenses.unfree;
    maintainers = with lib.maintainers; [ johnrtitor ];
    platforms = [ "x86_64-linux" ];
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    mainProgram = "opera";
  };
})
