{
  lib,
  stdenv,
  source,
  autoPatchelfHook,
  makeWrapper,
  wrapGAppsHook3,
  makeDesktopItem,
  copyDesktopItems,
  gtk3,
  glib,
  cairo,
  pango,
  gdk-pixbuf,
  atk,
  webkitgtk_4_1,
  icu,
  openssl,
  zlib,
  krb5,
  lttng-ust_2_12,
  nexttrace,
}:
let
  runtimeLibraries = [
    gtk3
    glib
    cairo
    pango
    gdk-pixbuf
    atk
    webkitgtk_4_1
    icu
    openssl
    zlib
    krb5
    lttng-ust_2_12
    stdenv.cc.cc.lib
  ];
in
stdenv.mkDerivation (finalAttrs: {
  inherit (source) pname version src;

  dontUnpack = true;
  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
    wrapGAppsHook3
    copyDesktopItems
  ];
  buildInputs = runtimeLibraries;
  dontBuild = true;
  # Stripping ReadyToRun PE assemblies breaks the bundled .NET runtime.
  dontStrip = true;
  dontWrapGApps = true;

  desktopItems = [
    (makeDesktopItem {
      name = "opentrace";
      desktopName = "OpenTrace";
      comment = "Visualized network route tracing";
      exec = "opentrace %U";
      icon = "opentrace";
      categories = [ "Network" ];
      terminal = false;
    })
  ];

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/lib/opentrace" "$out/bin"
    tar -xzf "$src" -C "$out/lib/opentrace"
    rm -f "$out/lib/opentrace/nexttrace"
    install -Dm644 "$out/lib/opentrace/icon.png" "$out/share/icons/hicolor/256x256/apps/opentrace.png"
    runHook postInstall
  '';

  postFixup = ''
    makeWrapper "$out/lib/opentrace/OpenTrace" "$out/bin/opentrace" \
      --chdir "$out/lib/opentrace" \
      --prefix PATH : "/run/wrappers/bin:${lib.makeBinPath [ nexttrace ]}" \
      --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath runtimeLibraries}" \
      "''${gappsWrapperArgs[@]}"
  '';

  meta = {
    description = "Visualized network route tracing with NextTrace";
    homepage = "https://github.com/Archeb/opentrace";
    changelog = "https://github.com/Archeb/opentrace/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.gpl3Only;
    platforms = [ "x86_64-linux" ];
    mainProgram = "opentrace";
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
