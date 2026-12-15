{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  desktop-file-utils,
  makeWrapper,
  patchelf,
  wrapGAppsHook3,
  cairo,
  dbus,
  gdk-pixbuf,
  glib,
  glib-networking,
  gsettings-desktop-schemas,
  gtk3,
  libsoup_3,
  webkitgtk_4_1,
  openssl,
  zlib,
  git,
  procps,
  which,
  xdg-utils,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "paseo-bun";
  version = "0.21.3-bun.1";

  src = fetchurl {
    url = "https://github.com/maci0/paseo-bun/releases/download/bun-aot-v${finalAttrs.version}/paseo-bun-desktop-${finalAttrs.version}-linux-x64-aot.tar.gz";
    hash = "sha256-OeytCE7r/4Z0cR3WP0qVcfWLvp2cVDk95/gShCdUans=";
  };

  nativeBuildInputs = [
    autoPatchelfHook
    desktop-file-utils
    makeWrapper
    patchelf
    wrapGAppsHook3
  ];
  buildInputs = [
    cairo
    dbus
    gdk-pixbuf
    glib
    glib-networking
    gsettings-desktop-schemas
    gtk3
    libsoup_3
    stdenv.cc.cc.lib
    webkitgtk_4_1
  ];

  dontConfigure = true;
  dontBuild = true;
  # The AOT executable contains Bun-specific ELF segments. Only change its
  # interpreter. Leave strip and generic RPATH rewriting off for this file.
  dontStrip = true;
  dontPatchELF = true;
  dontAutoPatchelf = true;
  dontWrapGApps = true;

  installPhase = ''
    runHook preInstall
    bundle="$out/lib/paseo-bun"
    mkdir -p "$bundle" "$out/bin"
    cp -a ./. "$bundle/"
    patchelf --set-interpreter "${stdenv.cc.bintools.dynamicLinker}" "$bundle/paseo-bun"
    autoPatchelf "$bundle/paseo-bun-desktop" "$bundle/node_modules" "$bundle/packages"

    desktop=share/applications/sh.paseo.bun.desktop
    icon=share/icons/hicolor/256x256/apps/sh.paseo.bun.png
    install -Dm644 "$desktop" "$out/$desktop"
    substituteInPlace "$out/$desktop" \
      --replace-fail 'Exec=paseo-bun-desktop' "Exec=$out/bin/paseo-bun-desktop"
    install -Dm644 "$icon" "$out/$icon"
    install -Dm644 LICENSE "$out/share/licenses/paseo-bun/LICENSE"
    runHook postInstall
  '';

  preFixup = ''
    # Tauri starts the sibling executable directly, so the desktop wrapper
    # must also supply the libraries used by Bun's embedded native addons.
    commonArgs=(
      --suffix PATH : "${lib.makeBinPath [ git procps which xdg-utils ]}"
      --suffix LD_LIBRARY_PATH : "${lib.makeLibraryPath [ stdenv.cc.cc.lib openssl zlib ]}"
    )
    makeWrapper "$out/lib/paseo-bun/paseo-bun" "$out/bin/paseo-bun" "''${commonArgs[@]}"
    makeWrapper "$out/lib/paseo-bun/paseo-bun-desktop" "$out/bin/paseo-bun-desktop" \
      "''${commonArgs[@]}" "''${gappsWrapperArgs[@]}"
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    export HOME="$TMPDIR/home" PASEO_HOME="$TMPDIR/home/.paseo"
    mkdir -p "$PASEO_HOME"
    test "$("$out/bin/paseo-bun" --version)" = "${builtins.head (lib.splitString "-bun." finalAttrs.version)}"
    test "$("$out/bin/paseo-bun-desktop" --version)" = "Paseo Bun Desktop ${finalAttrs.version}"
    desktop-file-validate "$out/share/applications/sh.paseo.bun.desktop"
    test -s "$out/share/icons/hicolor/256x256/apps/sh.paseo.bun.png"
    test -s "$out/lib/paseo-bun/packages/server/dist/server/web-ui/index.html"
    runHook postInstallCheck
  '';

  meta = {
    description = "Third-party Paseo fork with a Bun AOT CLI and daemon, Elysia and Tauri desktop";
    homepage = "https://github.com/maci0/paseo-bun";
    license = lib.licenses.asl20;
    mainProgram = "paseo-bun";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
