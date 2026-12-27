{
  lib,
  clangStdenv,
  fetchurl,
  perl,
  python3,
  ruby,
  bison,
  gperf,
  cmake,
  ninja,
  pkg-config,
  gettext,
  gobject-introspection,
  gnutls,
  libgcrypt,
  libgpg-error,
  openssl,
  cairo,
  wayland,
  wayland-protocols,
  wayland-scanner,
  libwebp,
  enchant,
  libx11,
  libxkbcommon,
  libavif,
  libepoxy,
  libjxl,
  at-spi2-core,
  expat,
  libxml2,
  libsoup_3,
  libsecret,
  libxslt,
  harfbuzzFull,
  hyphen,
  icu,
  libsysprof-capture,
  nettle,
  libtasn1,
  p11-kit,
  lcms2,
  libdrm,
  libinput,
  libjpeg,
  openjpeg,
  woff2,
  libgbm,
  sqlite,
  gst_all_1,
  bubblewrap,
  libseccomp,
  libbacktrace,
  systemdLibs,
  xdg-dbus-proxy,
  replaceVars,
  glib,
  unifdef,
  addDriverRunpath,
  libwpe,
  libwpe-fdo,
  librice,
  zlib,
  pcre2,
  geoclue2,
  enableGeoLocation ? true,
  systemdSupport ? lib.meta.availableOn clangStdenv.hostPlatform systemdLibs,
}:
clangStdenv.mkDerivation (finalAttrs: {
  pname = "wpewebkit";
  version = "2.55.2";

  src = fetchurl {
    url = "https://wpewebkit.org/releases/wpewebkit-${finalAttrs.version}.tar.xz";
    hash = "sha256-ck6GmV/tQMexBlrH8gmjUQOvfSN7AK/w2nGtq59eaeM=";
  };

  # Bind Nix store and host GPU driver paths inside the bubblewrap sandbox,
  # as nixpkgs' webkitgtk does.
  patches = [
    (replaceVars ./fix-bubblewrap-paths.patch {
      inherit (builtins) storeDir;
      inherit (addDriverRunpath) driverLink;
    })
  ];

  nativeBuildInputs = [
    bison
    cmake
    gettext
    gobject-introspection
    gperf
    ninja
    perl
    perl.pkgs.FileCopyRecursive
    pkg-config
    python3
    ruby
    glib
    unifdef
    wayland-scanner
    wayland-protocols
  ];

  buildInputs = [
    at-spi2-core
    enchant
    expat
    libavif
    libdrm
    libepoxy
    libgcrypt
    libgpg-error
    openssl
    libinput
    libjxl
    lcms2
    libwebp
    libxkbcommon
    libxml2
    libxslt
    libx11
    nettle
    p11-kit
    sqlite
    gst_all_1.gst-plugins-bad
    gst_all_1.gst-plugins-base
    harfbuzzFull
    hyphen
    icu
    libbacktrace
    libsysprof-capture
    libtasn1
    cairo
    libjpeg
    openjpeg
    woff2
    zlib
    pcre2
    libwpe
    libwpe-fdo
    librice
    libsecret
    libsoup_3
    libseccomp
    libgbm
    gnutls
  ]
  ++ lib.optionals systemdSupport [ systemdLibs ]
  ++ lib.optionals enableGeoLocation [ geoclue2 ]
  ++ [ wayland ];

  propagatedBuildInputs = [
    libwpe
    libwpe-fdo
    libsoup_3
  ];

  cmakeFlags = [
    "-DPORT=WPE"
    "-DCMAKE_BUILD_TYPE=Release"
    "-DENABLE_DOCUMENTATION=OFF"
    "-DENABLE_MINIBROWSER=OFF"
    "-DENABLE_WPE_PLATFORM=ON"
    "-DENABLE_WPE_LEGACY_API=ON"
    "-DENABLE_WEB_RTC=OFF"
    "-DENABLE_SPEECH_SYNTHESIS=OFF"
    "-DUSE_FLITE=OFF"
    "-DUSE_LIBBACKTRACE=OFF"
    "-DUSE_LIBSECRET=ON"
    "-DBWRAP_EXECUTABLE=${lib.getExe bubblewrap}"
    "-DDBUS_PROXY_EXECUTABLE=${lib.getExe xdg-dbus-proxy}"
    "-DWAYLAND_PROTOCOLS_DATADIR=${wayland-protocols}/share/wayland-protocols"
  ]
  ++ lib.optionals (!systemdSupport) [ "-DENABLE_JOURNALD_LOG=OFF" ];

  postPatch = ''
    patchShebangs .
  '';

  # Upstream's test suite needs a running Wayland compositor and downloads
  # WebKit layout-test fixtures at runtime.
  doCheck = false;

  requiredSystemFeatures = [ "big-parallel" ];

  passthru.updateScript = ./update.sh;

  meta = {
    description = "Embeddable web content engine (WPE port)";
    homepage = "https://wpewebkit.org/";
    license = lib.licenses.bsd2;
    # Linux-only: bubblewrap patch and hardcoded Linux tool paths.
    platforms = lib.platforms.linux;
    maintainers = [ lib.maintainers.lonerOrz ];
  };
})
