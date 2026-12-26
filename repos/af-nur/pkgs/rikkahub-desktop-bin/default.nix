{
  lib,
  stdenv,
  sources,
  makeWrapper,
  autoPatchelfHook,
  wrapGAppsHook3,
  cairo,
  dbus,
  gdk-pixbuf,
  glib,
  gtk3,
  libayatana-appindicator,
  libsoup_3,
  webkitgtk_4_1,
  unzip,
  zip,
  wl-clipboard,
  xclip,
  espeak-ng,
}:

stdenv.mkDerivation (finalAttrs:
let
  # Preview v7 split the Bun server from the new native Linux desktop shell.
  hasGui = lib.versionAtLeast (lib.replaceStrings [ "-preview-v" ] [ "-pre" ] finalAttrs.version) "2.0.0-pre7";
  server = if hasGui then "rikkahub-server" else "rikkahub-pc";
  runtimeDeps = [
    unzip
    zip
    wl-clipboard
    xclip
    espeak-ng
  ];
in
{
  pname = "rikkahub-desktop-bin";
  inherit (sources.rikkahub-desktop-bin) version src;

  nativeBuildInputs = [
    makeWrapper
    autoPatchelfHook
  ] ++ lib.optionals hasGui [
    glib
    wrapGAppsHook3
  ];

  buildInputs = lib.optionals hasGui [
    cairo
    dbus
    gdk-pixbuf
    glib
    gtk3
    libsoup_3
    stdenv.cc.cc.lib
    webkitgtk_4_1
  ];

  # Tauri loads the tray library with dlopen.
  runtimeDependencies = lib.optional hasGui (lib.getLib libayatana-appindicator);
  dontWrapGApps = true;
  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/lib/rikkahub $out/bin
    cp -r . $out/lib/rikkahub

    runHook postInstall
  '';

  preFixup = ''
    wrapperArgs=(
      --prefix PATH : ${lib.makeBinPath runtimeDeps}
      --run 'export RIKKAHUB_PC_DATA_DIR="$HOME/.rikkahub"'
    )
    makeShellWrapper $out/lib/rikkahub/${server} $out/bin/rikkahub-pc "''${wrapperArgs[@]}"
    ln -s rikkahub-pc $out/bin/rikkahub-desktop
  '' + lib.optionalString hasGui ''
    ln -s rikkahub-pc $out/bin/rikkahub-server
    makeShellWrapper $out/lib/rikkahub/rikkahub $out/bin/rikkahub \
      "''${wrapperArgs[@]}" "''${gappsWrapperArgs[@]}"
  '';

  meta = {
    description = "RikkaHub desktop prebuilt binary release";
    homepage = "https://github.com/yuh-G/rikkahub-desktop";
    mainProgram = "rikkahub-pc";
    license = {
      shortName = "rikkahub-segmented-dual";
      fullName = "RikkaHub Segmented Dual License";
      url = "https://github.com/yuh-G/rikkahub-desktop/blob/v${finalAttrs.version}/LICENSE";
      free = false;
      redistributable = true;
    };
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
  };
})
