{
  lib,
  sable-next,
  pkg-config,
  wrapGAppsHook3,
  makeBinaryWrapper,
  makeDesktopItem,
  copyDesktopItems,
  stdenv,
  desktop-file-utils,
  pnpm_12,
  nodejs_26,
  pnpmConfigHook,
  pnpmBuildHook,
  rustPlatform,
  electron_45,
  atk,
  aws-lc,
  cairo,
  dbus,
  gdk-pixbuf,
  glib,
  gtk3,
  openssl,
  libsoup_3,
  pango,
  pipewire,
  sqlcipher,
  wayland,
  webkitgtk_4_1,
  zstd,
  conf ? { },
}:

let
  pnpm = pnpm_12;
  nodejs = nodejs_26;
  electron = electron_45;
  sable' = sable-next.override { inherit conf; };
in
stdenv.mkDerivation (finalAttrs: {
  pname = "sable-next-desktop";
  inherit (sable-next.unwrapped)
    version
    src
    patches
    cargoDeps
    pnpmDeps
    ;

  __structuredAttrs = true;
  strictDeps = true;

  nativeBuildInputs = [
    nodejs
    pnpmConfigHook
    pnpmBuildHook
    pnpm

    rustPlatform.rust.rustc
    rustPlatform.rust.cargo
    rustPlatform.bindgenHook
    rustPlatform.cargoSetupHook

    desktop-file-utils
    makeBinaryWrapper
    copyDesktopItems
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    pkg-config
    wrapGAppsHook3
  ];

  buildInputs = [
    atk
    aws-lc
    cairo
    dbus
    gdk-pixbuf
    glib
    gtk3
    libsoup_3
    openssl
    pango
    pipewire
    sqlcipher
    webkitgtk_4_1
    zstd
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    wayland
  ];

  env = {
    LIBSQLITE3_SYS_USE_PKG_CONFIG = true;
    SABLE_BUILD_FLAVOR = "stable";
    VERSION = finalAttrs.version;
    ZSTD_SYS_USE_PKG_CONFIG = true;
  };

  buildPhase = ''
    runHook preBuild

    cp --no-preserve=all -r ${sable'} dist

    mkdir -p electron-dist
    cp -rL --no-preserve=all ${electron_45.dist}/. electron-dist/
    chmod -R u+w electron-dist

    pnpm --dir electron package --dir \
      ${
        if stdenv.hostPlatform.isLinux then
          "--linux"
        else if stdenv.hostPlatform.isDarwin then
          "--mac"
        else
          throw "Platform not supported"
      } \
      -c.electronDist="../electron-dist" \
      -c.electronVersion=${electron.version} \
      -c.extraMetadata.autoUpdate=false

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/share/lib/sable-next/dist"
    cp -r electron/release/*-unpacked/resources/app.asar* "$out/share/lib/sable-next/"
    cp -r dist/. "$out/share/lib/sable-next/dist/"

    install -m 444 -D src-tauri/icons/icon.png $out/share/icons/hicolor/512x512/apps/sable-next.png
    install -m 444 -D src-tauri/icons/icon.png $out/share/lib/sable-next/src-tauri/icons/icon.png

    makeBinaryWrapper '${lib.getExe electron}' "$out/bin/sable-next" \
      --add-flags "$out/share/lib/sable-next/app.asar" \
      --inherit-argv0

    ${lib.optionalString stdenv.hostPlatform.isDarwin ''
      mkdir -p "$out/bin"
      makeWrapper "$out/Applications/SableNext.app/Contents/MacOS/SableNext" "$out/bin/sable-next"
    ''}

    runHook postInstall
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "sable-next";
      exec = "sable-next";
      icon = "sable-next";
      desktopName = "Sable Next";
      comment = finalAttrs.meta.description;
      categories = [
        "Chat"
        "Network"
        "InstantMessaging"
      ];
      startupWMClass = "sable-next";
      terminal = false;
    })
  ];

  meta = {
    inherit (sable-next.meta)
      description
      homepage
      changelog
      license
      maintainers
      ;

    mainProgram = "sable-next";
  };
})
