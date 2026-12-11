{ lib
, stdenv
, sources
, dpkg
, autoPatchelfHook
, makeWrapper
, desktop-file-utils
, shared-mime-info

, alsa-lib
, at-spi2-core
, cairo
, cups
, expat
, gdk-pixbuf
, glib
, gsettings-desktop-schemas
, gtk3
, libdrm
, libgbm
, libsoup_3
, libx11
, libxcb
, libxcomposite
, libxdamage
, libxext
, libxfixes
, libxkbcommon
, libxrandr
, nspr
, nss
, pango
, sqlite
, udev
, webkitgtk_4_1
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "astrobox";
  inherit (sources.astrobox) version src;

  nativeBuildInputs = [
    dpkg
    autoPatchelfHook
    makeWrapper
  ];

  buildInputs = [
    alsa-lib
    at-spi2-core
    cairo
    cups
    expat
    gdk-pixbuf
    glib
    gsettings-desktop-schemas
    gtk3
    libdrm
    libgbm
    libsoup_3
    libx11
    libxcb
    libxcomposite
    libxdamage
    libxext
    libxfixes
    libxkbcommon
    libxrandr
    nspr
    nss
    pango
    sqlite
    udev
    webkitgtk_4_1
  ];

  unpackPhase = ''
    dpkg-deb -x $src .
  '';

  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/libexec $out/share/applications
    install -Dm755 usr/bin/AstroBox-ng $out/libexec/AstroBox-ng
    if [ -d usr/lib/AstroBox-ng ]; then
      mkdir -p $out/lib
      cp -r usr/lib/AstroBox-ng $out/lib/
    fi
    cp -r usr/share/icons $out/share/
    cp usr/share/applications/AstroBox.desktop $out/share/applications/

    runHook postInstall
  '';

  postFixup = ''
    makeWrapper $out/libexec/AstroBox-ng $out/bin/AstroBox-ng \
      --prefix PATH : ${lib.makeBinPath [ desktop-file-utils shared-mime-info ]} \
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath finalAttrs.buildInputs} \
      --prefix GSETTINGS_SCHEMA_DIR : ${lib.concatStringsSep ":" (map glib.getSchemaPath [ gtk3 gsettings-desktop-schemas ])}
  '';

  meta = with lib; {
    description = "Multifunctional toolbox designed for Xiaomi Vela wearable devices";
    homepage = "https://github.com/AstralSightStudios/AstroBox-NG";
    changelog = "https://github.com/AstralSightStudios/AstroBox-NG/releases/tag/v${finalAttrs.version}";
    sourceProvenance = [ sourceTypes.binaryNativeCode ];
    license = licenses.unfree;
    mainProgram = "AstroBox-ng";
    platforms = [ "x86_64-linux" ];
    maintainers = [ ];
    # The 2.2.6 upstream binary requires GLIBC_2.43; nixos-25.11 ships 2.40.
    broken = lib.versionOlder stdenv.cc.libc.version "2.43";
  };
})
