{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  desktop-file-utils,
  dpkg,
  nodejs_24,
  pkg-config,
  python3,
  ripgrep,
  vips,
  wrapGAppsHook3,
  cairo,
  dbus,
  gdk-pixbuf,
  glib,
  glib-networking,
  gtk3,
  libayatana-appindicator,
  libnotify,
  libsoup_3,
  webkitgtk_4_1,
  wl-clipboard,
  xclip,
  xdg-utils,
}:
let
  nodeAddonApiHash = "sha256-Gbh+LOOnf+wBIayX19sIiq4oqs//SBratQ1fYbcOaPQ=";
in
stdenv.mkDerivation (finalAttrs: {
  pname = "deepseek-harness-eac";
  version = "5.3.6";

  src = fetchurl {
    url = "https://github.com/Ebony-Vinyl/EAC-Desktop/releases/download/v${finalAttrs.version}/Deepseek.Harness.EAC_${finalAttrs.version}_amd64.deb";
    hash = "sha256-BazF54nRo5GdVr/CHxt/l7dk+b5I1f05p2EIYGYFovw=";
  };

  # sharp needs newer headers than node-pty. Keep the extra build-only
  # dependency outside the deployed node_modules and its integrity manifest.
  sharpHeaders = fetchurl {
    url = "https://registry.npmjs.org/node-addon-api/-/node-addon-api-8.9.0.tgz";
    hash = nodeAddonApiHash;
  };

  nativeBuildInputs = [
    autoPatchelfHook
    desktop-file-utils
    dpkg
    nodejs_24
    pkg-config
    python3
    wrapGAppsHook3
  ];
  buildInputs = [
    cairo
    dbus
    gdk-pixbuf
    glib
    glib-networking
    gtk3
    libsoup_3
    stdenv.cc.cc.lib
    vips
    webkitgtk_4_1
  ];

  dontConfigure = true;
  dontStrip = true;
  dontPatchELF = true;
  dontAutoPatchelf = true;

  unpackPhase = ''
    runHook preUnpack
    test "$(dpkg-deb -f "$src" Architecture)" = amd64
    test "$(dpkg-deb -f "$src" Version)" = "${finalAttrs.version}"
    dpkg-deb -x "$src" .
    mv "usr/lib/Deepseek Harness EAC" app
    runHook postUnpack
  '';

  buildPhase = ''
    runHook preBuild
    export HOME="$TMPDIR/home"
    mkdir -p "$HOME"
    (
      cd app/dsh-desktop/node_modules
      gyp=${nodejs_24}/lib/node_modules/npm/node_modules/node-gyp/bin/node-gyp.js
      node "$gyp" rebuild --nodedir=${nodejs_24} -C node-pty
      install -m755 node-pty/build/Release/pty.node node-pty/prebuilds/linux-x64/pty.node
      # node-gyp also writes Makefiles next to the out-of-tree headers.
      rm -r node-pty/build node-pty/node-addon-api

      mkdir -p sharp/node_modules/node-addon-api
      tar -xf "$sharpHeaders" --strip-components=1 -C sharp/node_modules/node-addon-api
      node -e 'if (!require("./sharp/dist/libvips.cjs").useGlobalLibvips()) process.exit(1)'
      node "$gyp" rebuild --nodedir=${nodejs_24} -C sharp/src -j "$NIX_BUILD_CORES"
      addon=$(basename @img/sharp-linux-x64/lib/*.node)
      install -m755 "sharp/src/build/Release/$addon" "@img/sharp-linux-x64/lib/$addon"
      rm -r sharp/src/build sharp/src/node_modules sharp/node_modules/node-addon-api
      rmdir sharp/node_modules

      # Keep the npm export resolvable while using libvips' native SONAME.
      cd @img/sharp-libvips-linux-x64
      bundled=$(basename lib/libvips-cpp.so.*)
      rm "lib/$bundled"
      ln -s ${lib.getLib vips}/lib/libvips-cpp.so lib/libvips-cpp.so
      substituteInPlace package.json --replace-fail "$bundled" libvips-cpp.so
    )
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    # The shell looks beside current_exe() first when /usr/lib is unavailable.
    # Preserve the paths used by the sidecar, including its private npm CLI.
    rm app/dsh-desktop/vendor/node/node
    rm -r app/dsh-desktop/vendor/npm
    ln -s ${nodejs_24}/bin/node app/dsh-desktop/vendor/node/node
    ln -s ${nodejs_24}/lib/node_modules/npm app/dsh-desktop/vendor/npm
    ln -sf ${lib.getExe ripgrep} app/dsh-desktop/node_modules/@vscode/ripgrep-linux-x64/bin/rg
    app="$out/lib/deepseek-harness-eac"
    mkdir -p "$out/bin" "$out/lib"
    cp -a app "$app"
    install -m755 usr/bin/dsh-eac-shell "$app/dsh-eac-shell"
    autoPatchelf "$app/dsh-eac-shell"
    ln -s "$app/dsh-eac-shell" "$out/bin/deepseek-harness-eac"

    # Upstream counted .bin as an npm package in the 5.3.6 manifest.
    # Check its dsh shim instead of package.json, retaining the file count.
    substituteInPlace "$app/dsh-desktop/bundle-integrity.js" \
      --replace-fail "if (!fs.existsSync(path.join(pkgDir, 'package.json')))" \
                     "if (!fs.existsSync(path.join(pkgDir, name === '.bin' ? 'dsh' : 'package.json')))"

    # Cordis needs the ESM loader to import plugins from the user's profile.
    # Its native fallback assumes the upstream Node binary's exact layout.
    # Use Cordis' supported flag only for the local DSH web worker.
    substituteInPlace "$app/dsh-desktop/lib/desktop/boot-server.js" \
      --replace-fail "['--use-system-ca', bin, '--profile'" \
                     "['--expose-internals', '--use-system-ca', bin, '--profile'"

    # Node 24.22 copies the store's 0555 directory modes. Pre-create the
    # profile directories so EAC can stamp and refresh transitive dependencies.
    substituteInPlace "$app/dsh-desktop/lib/desktop/companion-sync.js" \
      --replace-fail 'fs.cpSync(src, dest, { recursive: true });' \
                     'fs.cpSync(src, dest, { recursive: true, filter(from, to) {
                         if (fs.lstatSync(from).isDirectory()) fs.mkdirSync(to, { recursive: true });
                         return true;
                     } });'

    desktop="$out/share/applications/deepseek-harness-eac.desktop"
    install -Dm644 "usr/share/applications/Deepseek Harness EAC.desktop" "$desktop"
    substituteInPlace "$desktop" \
      --replace-fail 'Exec=dsh-eac-shell' 'Exec=deepseek-harness-eac' \
      --replace-fail 'Categories=' 'Categories=Development;'
    desktop-file-validate "$desktop"
    icon=share/icons/hicolor/900x900/apps/dsh-eac-shell.png
    install -Dm644 "usr/$icon" "$out/$icon"
    runHook postInstall
  '';

  preFixup = ''
    gappsWrapperArgs+=(
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [ libayatana-appindicator ]}
      --prefix PATH : ${lib.makeBinPath [
        libnotify
        nodejs_24
        ripgrep
        wl-clipboard
        xclip
        xdg-utils
      ]}
    )
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    export HOME="$TMPDIR/home" XDG_CONFIG_HOME="$TMPDIR/config" XDG_DATA_HOME="$TMPDIR/data"
    export XDG_CACHE_HOME="$TMPDIR/cache" DSH_HOME="$TMPDIR/dsh"
    mkdir -p "$HOME"
    (
      cd "$out/lib/deepseek-harness-eac/dsh-desktop"
      vendor/node/node vendor/npm/bin/npm-cli.js --version
      node_modules/@vscode/ripgrep-linux-x64/bin/rg --version
      vendor/node/node --expose-internals -e '
        const { ModuleLoader } = require("@deepseek-ai/cordis-plugin-loader");
        if (!ModuleLoader.fromInternal()?.import) throw new Error("Missing Cordis ESM loader");
      '
      vendor/node/node -e '
        const assert = require("node:assert/strict");
        const integrity = require("./bundle-integrity.js");
        const manifest = require("./bundle-manifest.json");
        const result = integrity.verifyBundle("node_modules", manifest);
        if (!result.ok || result.skipped) throw new Error(JSON.stringify(result));
        assert.deepEqual(integrity.buildBundleManifest("node_modules"), manifest);
        const sharp = require("sharp");
        sharp({create: {width: 2, height: 2, channels: 3, background: "red"}})
          .png().toBuffer().then(buf => assert.equal(buf.toString("ascii", 1, 4), "PNG"));
        require("node-pty");
      '
    )
    timeout 30 "$out/bin/deepseek-harness-eac" --bridge-test
    runHook postInstallCheck
  '';

  meta = {
    description = "Tauri desktop workbench with the EAC DeepSeek Harness plugin runtime";
    homepage = "https://github.com/Ebony-Vinyl/EAC-Desktop";
    license = lib.licenses.mit;
    mainProgram = "deepseek-harness-eac";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
