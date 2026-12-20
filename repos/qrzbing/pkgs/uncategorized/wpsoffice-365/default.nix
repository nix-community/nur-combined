{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  # wpsoffice dependencies
  alsa-lib,
  fontconfig,
  freetype,
  gtk3,
  libbsd,
  libgbm,
  libjpeg,
  libmysqlclient,
  libpulseaudio,
  libsForQt5,
  libtool,
  libusb1,
  libxdamage,
  libxkbcommon,
  libxscrnsaver,
  libxtst,
  libxv,
  libxxf86vm,
  nspr,
  udev,
  unixodbc,
  # wpsoffice runtime dependencies
  cups,
  dbus,
  libva,
  pango,
}:

let
  version = "12.1.2.30327";

  sources = {
    x86_64-linux = fetchurl {
      name = "wpsoffice-365-${version}-x86_64.deb";
      url = "https://pubwps-wps365-obs.wpscdn.cn/download/Linux/30327/wps-office_12.1.2.30327.AK.preread.sw.365_873354_amd64.deb";
      hash = "sha256-KNFXTdW4U2uVIKHgD2PfQJn0J52mlW8EzjNID7HECS8=";
    };
    aarch64-linux = fetchurl {
      name = "wpsoffice-365-${version}-aarch64.deb";
      url = "https://pubwps-wps365-obs.wpscdn.cn/download/Linux/30327/wps-office_12.1.2.30327.AK.preread.sw.365_873366_arm64.deb";
      hash = "sha256-n3dfnWL3UGbfQKRxWnu1IVe/wCxMzYr30+xrSIVOhdA=";
    };
  };

  src =
    sources.${stdenv.hostPlatform.system}
      or (throw "Unsupported system: ${stdenv.hostPlatform.system}");
in
stdenv.mkDerivation {
  pname = "wpsoffice-365";
  inherit version src;

  nativeBuildInputs = [
    autoPatchelfHook
  ];

  # libksaiengine.so.1.0.0 links an optional proprietary libksailite.so not shipped in the deb.
  autoPatchelfIgnoreMissingDeps = [ "libksailite.so" ];

  buildInputs = [
    alsa-lib
    fontconfig
    freetype
    gtk3
    libbsd
    libgbm
    libjpeg
    libpulseaudio
    libsForQt5.qtbase
    libtool
    libusb1
    libva
    libxdamage
    libxkbcommon
    libxscrnsaver
    libxtst
    libxv
    libxxf86vm
    nspr
    udev
    unixodbc
  ];

  runtimeDependencies = map lib.getLib [
    cups
    dbus
    pango
    udev
  ];

  dontWrapQtApps = true;
  dontStrip = true;

  unpackPhase = ''
    ar x "$src"
    tar -xf data.tar.xz

    # Drop the separate ~1.1 GB Xiezuo Electron IM client and its bundled libs
    # so autoPatchelfHook cannot cross-link WPS Office against Xiezuo copies.
    rm -rf opt/xiezuo usr/share/applications/xiezuo.desktop

    # Remove unneeded files and bundled libraries that conflict with Nix libs
    # (notably arm64's legacy libfreetype.so.6.12.1 vs fontconfig 2.17+).
    rm -f usr/bin/misc
    rm -rf usr/share/{doc,locale,templates}
    rm -rf opt/kingsoft/wps-office/{desktops,INSTALL,templates}
    rm -rf opt/kingsoft/wps-office/office6/nplibs
    rm -f opt/kingsoft/wps-office/office6/lib{peony-wpsprint-menu-plugin,bz2,freetype,jpeg,stdc++,gcc_s,odbc*,dbus-1}.so*
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p "$out"
    cp -r opt "$out/"
    cp -r usr/{bin,share} "$out/"

    patchShebangs "$out/bin"

    for i in "$out"/bin/*; do
      substituteInPlace "$i" \
        --replace-fail /opt/kingsoft/wps-office "$out/opt/kingsoft/wps-office"
    done

    for i in "$out"/share/applications/*.desktop; do
      substituteInPlace "$i" \
        --replace-quiet /usr/bin "$out/bin" \
        --replace-quiet /opt/kingsoft/wps-office "$out/opt/kingsoft/wps-office"
    done

    runHook postInstall
  '';

  preFixup = ''
    # dlopen dependency
    patchelf --add-needed libudev.so.1 "$out/opt/kingsoft/wps-office/office6/addons/cef/libcef.so"
    ${lib.optionalString stdenv.hostPlatform.isx86_64 ''
      patchelf --replace-needed libmysqlclient.so.18 libmysqlclient.so "$out/opt/kingsoft/wps-office/office6/libFontWatermark.so"
      patchelf --add-rpath "${lib.getLib libmysqlclient}/lib/mariadb" "$out/opt/kingsoft/wps-office/office6/libFontWatermark.so"
    ''}
  '';

  meta = {
    description = "WPS 365 Office Suite (Writer, Presentation, Spreadsheets, and PDF)";
    homepage = "https://365.wps.cn";
    changelog = "https://linux.wps.cn/wpslinuxlog";
    license = lib.licenses.unfree;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = lib.attrNames sources;
    mainProgram = "wps";
    maintainers = with lib.maintainers; [ qrzbing ];
  };
}
