{
  lib,
  stdenv,
  dpkg,
  autoPatchelfHook,
  makeShellWrapper,
  wrapGAppsHook3,
  writeShellApplication,
  coreutils,
  gnused,

  alsa-lib,
  at-spi2-core,
  cups,
  glib,
  gtk3,
  libdrm,
  libgbm,
  libgcrypt,
  libGL,
  libkrb5,
  libnotify,
  libpulseaudio,
  libsecret,
  libssh2,
  libuuid,
  libxdamage,
  libayatana-appindicator,
  nettle_3,
  nss,
  systemdLibs,
  xdg-utils,

  pname,
  passthru,
  meta,
  commandLineArgs,
  disableAutoUpdate,
  ...
}:

let
  versionConfigScript = writeShellApplication {
    name = "qq-version-config.sh";
    runtimeInputs = [
      coreutils
      gnused
    ];
    text = lib.readFile ./version-config.sh;
  };
in

stdenv.mkDerivation (finalAttrs: {
  inherit pname;
  inherit (finalAttrs.passthru.source) version;
  inherit (finalAttrs.passthru) src;

  nativeBuildInputs = [
    autoPatchelfHook
    makeShellWrapper
    wrapGAppsHook3
    dpkg
  ];

  buildInputs = [
    alsa-lib
    at-spi2-core
    cups
    glib
    gtk3
    libdrm
    libgbm
    libgcrypt
    libkrb5
    libpulseaudio
    libsecret
    nss
    libxdamage
    nettle_3
    libssh2
  ];

  dontWrapGApps = true;

  runtimeDependencies = map lib.getLib [
    systemdLibs
    libkrb5
  ];

  installPhase = ''
    runHook preInstall

    mkdir -p $out/bin
    cp -r opt $out/opt
    cp -r usr/share $out/share

    # Remove bundled libssh2 copies that conflict with the system one.
    rm -f $out/opt/QQ/resources/app/libssh2.so.1
    rm -f $out/opt/QQ/resources/app/avsdk/bugly/libssh2.so.1

    # Remove duplicates shadowed by the app root copies resolved via RPATH.
    rm -f \
      $out/opt/QQ/resources/app/avsdk/bugly/libbugly.so \
      $out/opt/QQ/resources/app/avsdk/bugly/libunwind.so.8 \
      $out/opt/QQ/resources/app/avsdk/bugly/libunwind-x86_64.so.8 \
      $out/opt/QQ/resources/app/AudioFoundation.dylib

    substituteInPlace $out/share/applications/qq.desktop \
      --replace-fail "/opt/QQ/qq" "$out/bin/qq" \
      --replace-fail "/usr/share" "$out/share"

    makeShellWrapper $out/opt/QQ/qq $out/bin/qq \
      --prefix PATH : "${lib.makeBinPath [ xdg-utils ]}" \
      --prefix XDG_DATA_DIRS : "$GSETTINGS_SCHEMAS_PATH" \
      --prefix LD_LIBRARY_PATH : "$out/opt/QQ/resources/app/sharp-lib" \
      --prefix LD_PRELOAD : "${lib.makeLibraryPath [ libssh2 ]}/libssh2.so.1" \
      --prefix LD_LIBRARY_PATH : "${
        lib.makeLibraryPath [
          libGL
          libuuid
        ]
      }" \
      --add-flags "\''${NIXOS_OZONE_WL:+\''${WAYLAND_DISPLAY:+--ozone-platform-hint=auto --enable-features=WaylandWindowDecorations --enable-wayland-ime=true --wayland-text-input-version=3}}" \
      ${
        lib.optionalString (commandLineArgs != "") "--add-flags ${lib.escapeShellArg commandLineArgs}"
      } \
      "''${gappsWrapperArgs[@]}" \
      ${lib.optionalString disableAutoUpdate ''
        --set INTERNAL_VERSION "$(sed -n 's/.*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' $out/opt/QQ/resources/app/package.json)" \
        --run '${lib.getExe versionConfigScript} || true'
      ''}

    ln -s ${lib.getLib libayatana-appindicator}/lib/libayatana-appindicator3.so.1 \
      $out/opt/QQ/libappindicator3.so
    ln -s ${lib.getLib libnotify}/lib/libnotify.so.4 \
      $out/opt/QQ/libnotify.so

    runHook postInstall
  '';

  passthru = passthru finalAttrs // {
    inherit versionConfigScript;
  };
  meta = meta finalAttrs;
})
