{
  _7zz,
  asar,
  ast-grep,
  at-spi2-core,
  bash,
  buildGoModule,
  bubblewrap,
  callPackage,
  coreutils,
  electron_44,
  glib,
  gst_all_1,
  lib,
  nodejs,
  pipewire,
  pkg-config,
  python3,
  rustPlatform,
  stdenvNoCC,
  xdg-utils,
  enableBubblewrap ? true,
  extraArgs ? [ ],
  extraRuntimePackages ? [ ],
  source ? callPackage ./source.nix { },
  crxSource ? callPackage ./crx-source.nix { },
}:

let
  capturePython = python3.withPackages (ps: [
    ps.pygobject3
    ps.gst-python
  ]);

  giTypelibPath = lib.concatStringsSep ":" [
    "${glib.out}/lib/girepository-1.0"
    "${gst_all_1.gstreamer.out}/lib/girepository-1.0"
    "${gst_all_1.gst-plugins-base.out}/lib/girepository-1.0"
  ];

  gstPluginPath = lib.concatStringsSep ":" [
    "${gst_all_1.gstreamer.out}/lib/gstreamer-1.0"
    "${gst_all_1.gst-plugins-base.out}/lib/gstreamer-1.0"
    "${gst_all_1.gst-plugins-good.out}/lib/gstreamer-1.0"
    "${pipewire.out}/lib/gstreamer-1.0"
  ];

  gstPluginScanner = "${gst_all_1.gstreamer.out}/libexec/gstreamer-1.0/gst-plugin-scanner";

  geminiNative = rustPlatform.buildRustPackage {
    pname = "gemini-native-linux";
    version = source.version;

    src = source.src;
    cargoRoot = "gemini-desktop-bin";
    buildAndTestSubdir = "gemini-desktop-bin";
    cargoDeps = rustPlatform.importCargoLock (import ./cargo-lock.nix);

    nativeBuildInputs = [ pkg-config ];
    buildInputs = [
      at-spi2-core
      glib
    ];

    installPhase = ''
      runHook preInstall

      lib_path="$(find target -path '*/release/libgemini_native.so' -print -quit)"
      test -n "$lib_path"
      install -Dm755 "$lib_path" "$out/lib/gemini_native.node"

      runHook postInstall
    '';

    meta = {
      description = "Native Linux N-API addon for Gemini Desktop";
      license = lib.licenses.mit;
      platforms = [ "x86_64-linux" ];
    };
  };

  geminiConnector = buildGoModule {
    pname = "gemini-connector";
    version = source.version;

    src = source.src;
    modRoot = "gemini-desktop-bin/connector";
    vendorHash = source.vendorHash;

    env.CGO_ENABLED = "0";
    subPackages = [ "cmd/gemini-connector" ];
    ldflags = [
      "-s"
      "-w"
    ];

    nativeCheckInputs = [ python3 ];
    postCheck = ''
      HOME="$TMPDIR" go test ./internal/...
    '';

    meta = {
      description = "Local Tasks connector for Gemini Desktop Linux";
      license = lib.licenses.mit;
      platforms = [ "x86_64-linux" ];
    };
  };

  runtimePath = lib.makeBinPath (
    [
      xdg-utils
      coreutils
    ]
    ++ lib.optional enableBubblewrap bubblewrap
    ++ extraRuntimePackages
  );

  extraArgsShell = lib.escapeShellArgs extraArgs;
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "gemini-desktop-linux";
  inherit (crxSource) version;

  dontUnpack = true;

  nativeBuildInputs = [
    _7zz
    asar
    ast-grep
    nodejs
  ];

  buildPhase = ''
    runHook preBuild

    mkdir -p installer payload
    7zz x -y "${crxSource.src}" -oinstaller \
      "GeminiSetup-teamfood-${finalAttrs.version}_uncompressed.exe" >/dev/null
    7zz x -y "installer/GeminiSetup-teamfood-${finalAttrs.version}_uncompressed.exe" -opayload \
      "app-${finalAttrs.version}/resources/*" "app-${finalAttrs.version}/GEMINI_BUILD_INFO.txt" >/dev/null
    asar extract "payload/app-${finalAttrs.version}/resources/app.asar" app
    rm -f app/src/gemini_native.node app/assets/icon.ico

    GEMINI_PKGVER="${finalAttrs.version}" node "${source.src}/gemini-desktop-bin/prepare.cjs" \
      "$PWD/app" "${source.src}/gemini-desktop-bin/linux-patches.json"

    install -Dm644 "${source.src}/gemini-desktop-bin/linux.cjs" app/src/linux.cjs
    install -Dm644 "${source.src}/gemini-desktop-bin/linux-auth.cjs" app/src/linux-auth.cjs
    install -Dm644 "${source.src}/gemini-desktop-bin/linux-capture.cjs" app/src/linux-capture.cjs
    install -Dm644 "${source.src}/gemini-desktop-bin/linux-capture.py" app/src/linux-capture.py
    install -Dm644 "${source.src}/gemini-desktop-bin/linux-userscripts.cjs" app/src/linux-userscripts.cjs
    install -Dm644 "${source.src}/gemini-desktop-bin/linux-settings-userscripts.js" \
      app/src/settings/linux-settings-userscripts.js
    install -Dm644 "${source.src}/gemini-desktop-bin/linux-whats-new.cjs" app/src/linux-whats-new.cjs
    install -Dm644 "${source.src}/gemini-desktop-bin/release-notes.json" app/release-notes.json

    for wn_file in "${source.src}/gemini-desktop-bin/whats_new/"*; do
      [ -f "$wn_file" ] || continue
      install -Dm644 "$wn_file" "app/src/whats_new/$(basename "$wn_file")"
    done

    for builtin in "${source.src}/userscripts/"*.js; do
      [ -f "$builtin" ] || continue
      install -Dm644 "$builtin" "app/userscripts/$(basename "$builtin")"
    done

    install -Dm755 "${geminiNative}/lib/gemini_native.node" app/src/gemini_native.node
    install -Dm755 "${geminiConnector}/bin/gemini-connector" app/gemini-connector

    runHook postBuild
  '';

  doCheck = true;
  checkPhase = ''
        runHook preCheck

        node --check app/src/main.js
        node --check app/src/linux.cjs
        node --check app/src/linux-auth.cjs
        node --check app/src/linux-capture.cjs
        node --check app/src/linux-userscripts.cjs
        node --check app/src/settings/linux-settings-userscripts.js
        node --check app/src/linux-whats-new.cjs
        node --check app/src/whats_new/whats_new.js
        node --check app/src/whats_new/whats_new_preload.js
        node -e 'JSON.parse(require("node:fs").readFileSync(process.argv[1], "utf8"))' app/release-notes.json
        for builtin in app/userscripts/*.js; do
          [ -f "$builtin" ] || continue
          node --check "$builtin"
        done

        export GEMINI_SCREEN_CAPTURE_PYTHON="${capturePython}/bin/python3"
        export GI_TYPELIB_PATH="${giTypelibPath}"
        export GST_PLUGIN_SCANNER="${gstPluginScanner}"
        export GST_PLUGIN_SCANNER_1_0="${gstPluginScanner}"
        export GST_PLUGIN_SYSTEM_PATH_1_0="${gstPluginPath}"

        "${capturePython}/bin/python3" -I -c '
    import gi
    gi.require_version("Gst", "1.0")
    gi.require_version("GstVideo", "1.0")
    from gi.repository import Gio, GLib, Gst, GstVideo
    Gst.init(None)
    missing = [
        name
        for name in ("pipewiresrc", "videoconvertscale", "pngenc", "fakesink", "videotestsrc")
        if Gst.ElementFactory.find(name) is None
    ]
    if missing:
        raise SystemExit(f"missing GStreamer elements: {missing}")
    '

        HOME="$TMPDIR" node --test "${source.src}/gemini-desktop-bin/linux-render-throttle.test.cjs"
        HOME="$TMPDIR" node --test "${source.src}/gemini-desktop-bin/linux-capture.test.cjs"

        HOME="$TMPDIR" ELECTRON_RUN_AS_NODE=1 "${electron_44}/bin/electron" -e '
    const addon = require(process.argv[1]);
    const ping = addon.ping();
    if (ping !== "gemini-native-linux") {
      throw new Error("Unexpected gemini_native.node ping: " + ping);
    }
    console.log("N-API check OK:", ping, "electron=" + process.versions.electron);
    ' "$PWD/app/src/gemini_native.node"

        runHook postCheck
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/lib/gemini-desktop" "$out/bin"
    cp -a app/. "$out/lib/gemini-desktop/"

    install -Dm644 "${source.src}/gemini-desktop-bin/com.google.Gemini.desktop" \
      "$out/share/applications/com.google.Gemini.desktop"
    install -Dm644 app/assets/icon.png \
      "$out/share/icons/hicolor/256x256/apps/gemini-desktop.png"
    install -Dm644 "${source.src}/gemini-desktop-bin/LICENSE" \
      "$out/share/licenses/gemini-desktop-linux/LICENSE"
    install -Dm644 "${source.src}/gemini-desktop-bin/UPSTREAM-NOTICE" \
      "$out/share/licenses/gemini-desktop-linux/UPSTREAM-NOTICE"
    install -Dm644 "${source.src}/README.md" \
      "$out/share/doc/gemini-desktop-linux/README.md"

    install -Dm755 "${./gemini-desktop.sh}" "$out/bin/gemini-desktop"
    substituteInPlace "$out/bin/gemini-desktop" \
      --replace-fail "@bash@" "${bash}" \
      --replace-fail "@extraArgs@" "${extraArgsShell}" \
      --replace-fail "@runtimePath@" "${runtimePath}" \
      --replace-fail "@capturePython@" "${capturePython}" \
      --replace-fail "@giTypelibPath@" "${giTypelibPath}" \
      --replace-fail "@gstPluginScanner@" "${gstPluginScanner}" \
      --replace-fail "@gstPluginPath@" "${gstPluginPath}" \
      --replace-fail "@electron@" "${electron_44}" \
      --replace-fail "@out@" "$out"

    runHook postInstall
  '';

  passthru = {
    inherit
      capturePython
      geminiConnector
      geminiNative
      giTypelibPath
      gstPluginScanner
      gstPluginPath
      ;
    electron = electron_44;
    goModules = geminiConnector.goModules;
  };

  meta = {
    description = "Unofficial Linux port of the official Google Gemini desktop app";
    homepage = "https://github.com/xxnuo/gemini-desktop-linux";
    changelog = "https://github.com/xxnuo/gemini-desktop-linux/releases/tag/${source.rev}";
    license = [
      lib.licenses.unfree
      lib.licenses.mit
    ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "gemini-desktop";
  };
})
