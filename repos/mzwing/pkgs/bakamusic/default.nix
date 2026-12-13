# Electron app using nixpkgs Electron, source-built koffi, sharp and Rust media/plugin runtime
{
  lib,
  stdenv,
  callPackage,
  source,
  fetchNpmDeps,
  npmHooks,
  makeBinaryWrapper,
  makeShellWrapper,
  wrapGAppsHook3,
  addDriverRunpath,
  nodejs_24,
  electron,
  electron_45 ? electron,
  gst_all_1,
  libGL,
  libva,
  vulkan-loader,
  vips,
  gsettings-desktop-schemas,
  glib,
  gtk3,
  gtk4,
  pkg-config,
  binutils,
  python3,
  patchelf,
  zip,
  writeText,
  xdg-utils,
  xprop,
  xwininfo,
}: let
  pname = "bakamusic";
  inherit (source) src version;

  electronPkg = electron_45;

  koffi = callPackage ./koffi.nix {};

  pluginRuntime = callPackage ./plugin-runtime.nix {inherit source;};

  # baka-video dlopens GStreamer, VA-API and wgpu backends inside a sanitized child environment
  gstPlugins = with gst_all_1; [
    gstreamer
    gst-plugins-base
    gst-plugins-good
    gst-plugins-bad
  ];
  videoRuntimeLibraries = [
    gst_all_1.gstreamer
    gst_all_1.gst-plugins-base
    libGL
    libva
    vulkan-loader
  ];

  # Runtime architecture names with non-building evaluation fallbacks.
  electronArch =
    {
      x86_64-linux = "x64";
      aarch64-linux = "arm64";
    }.${
      stdenv.hostPlatform.system
    } or "x64";
  koffiTriplet =
    {
      x86_64-linux = "linux_x64";
      aarch64-linux = "linux_arm64";
    }.${
      stdenv.hostPlatform.system
    } or "linux_x64";

  npmDepsHash = "sha256-wigZVfLWROikGZlFr2o33ygp6c4Zg1iG2KOMdm4907Q=";
  npmDeps = fetchNpmDeps {
    inherit pname version src;
    hash = npmDepsHash;
    # Cache registry metadata needed by npm overrides.
    fetcherVersion = 2;
  };

  desktopFile = writeText "bakamusic.desktop" ''
    [Desktop Entry]
    Type=Application
    Name=BakaMusic
    Comment=Plugin-based, customizable, ad-free music player
    Exec=bakamusic %u
    Icon=bakamusic
    Terminal=false
    Categories=AudioVideo;Audio;Player;
    MimeType=x-scheme-handler/bakamusic;
    StartupWMClass=BakaMusic
  '';
in
  stdenv.mkDerivation {
    inherit pname src version;

    nativeBuildInputs = [
      makeBinaryWrapper
      makeShellWrapper
      wrapGAppsHook3
      nodejs_24
      npmHooks.npmConfigHook
      python3 # node-gyp (sharp)
      pkg-config # sharp's global-libvips probe
      binutils # readelf, used by sharp's ABI check
      patchelf # installCheck rpath assertions
      zip # synthesizing the Electron runtime zip
    ];

    buildInputs = [
      vips # sharp --build-from-source against the system libvips
      # Additional GSettings schemas for the wrapper.
      gsettings-desktop-schemas
      glib
      gtk3
      gtk4
    ];

    inherit npmDeps;

    # Skip dependency scripts and rebuild required native modules explicitly.
    npmRebuildFlags = ["--ignore-scripts"];

    dontNpmBuild = true;
    makeCacheWritable = true;

    env = {
      ELECTRON_SKIP_BINARY_DOWNLOAD = "1";
      SHARP_FORCE_GLOBAL_LIBVIPS = "1";
    };

    postPatch = ''
      # Reuse the repaired lockfile from the npm dependency output.
      cp ${npmDeps}/package-lock.json package-lock.json

      # Disable Husky outside a git checkout.
      npm pkg delete scripts.prepare

      # Stamp the release version without changing the lockfile.
      npm pkg set "version=${version}"

      # Use a synthesized nixpkgs Electron zip offline.
      substituteInPlace forge.config.ts \
        --replace-fail '        executableName: "BakaMusic",' $'        electronZipDir: process.env.BAKAMUSIC_ELECTRON_ZIP_DIR,\n        executableName: "BakaMusic",'
    '';

    preBuild = ''
      # Replace extract-zip 2 with Electron's Node 24-compatible implementation.
      substituteInPlace node_modules/@electron/packager/dist/unzip.js \
        --replace-fail 'require("extract-zip")' 'require("@electron-internal/extract-zip")'

      # Synthesize electron-packager's expected runtime zip from nixpkgs Electron.
      electron_version=$(node -p "require('electron/package.json').version")
      if [[ $electron_version != "${electronPkg.version}" ]]; then
        echo "WARNING: npm electron $electron_version differs from nixpkgs electron ${electronPkg.version}; using the nixpkgs runtime" >&2
      fi
      export BAKAMUSIC_ELECTRON_ZIP_DIR="$PWD/.electron-zips"
      mkdir -p "$BAKAMUSIC_ELECTRON_ZIP_DIR"

      # Zip a writable copy so packager can replace default_app.asar.
      electron_dist=$(mktemp -d)
      cp -r ${electronPkg.dist}/. "$electron_dist"
      chmod -R u+w "$electron_dist"
      (
        cd "$electron_dist"
        # Skip compression for this short-lived local zip.
        zip -X -0 -q -r "$BAKAMUSIC_ELECTRON_ZIP_DIR/electron-v$electron_version-linux-${electronArch}.zip" .
      )
      rm -rf "$electron_dist"

      # Rebuild sharp against nixpkgs libvips and replace its platform binary.
      npm run build --prefix node_modules/sharp
      cp node_modules/sharp/src/build/Release/sharp-linux-*.node \
        node_modules/@img/sharp-linux-${electronArch}/sharp.node

      # Remove foreign and fallback sharp binaries.
      rm -rf node_modules/@img/sharp-libvips-*
      for dir in node_modules/@img/sharp-*; do
        [[ $dir == "node_modules/@img/sharp-linux-${electronArch}" ]] || rm -rf "$dir"
      done

      # Replace prebuilt koffi with the source build.
      koffi_dir=node_modules/@koromix/koffi-linux-${electronArch}
      cp ${koffi}/lib/koffi/${koffiTriplet}/koffi.node "$koffi_dir/${koffiTriplet}/koffi.node"
      rm -rf "$koffi_dir"/musl_*
      for dir in node_modules/@koromix/koffi-*; do
        [[ $dir == "$koffi_dir" ]] || rm -rf "$dir"
      done
      # Verify the source-built koffi version without package exports.
      node -e '
        const native = require("./" + process.argv[1]);
        const expected = JSON.parse(
          require("fs").readFileSync("node_modules/koffi/package.json", "utf8")
        ).version;
        if (native.version !== expected) {
          throw new Error(`koffi native ''${native.version} != ''${expected}`);
        }
      ' "$koffi_dir/${koffiTriplet}/koffi.node"

      # Let the upstream script stage and smoke-test the crate2nix-built runtime, with a no-op cargo
      plugin_target=$(mktemp -d)
      mkdir -p "$plugin_target/release"
      ln -s ${pluginRuntime}/bin/baka-plugin-runtime "$plugin_target/release/"
      CARGO=true CARGO_TARGET_DIR=$plugin_target npm run build:plugin-runtime
    '';

    buildPhase = ''
      runHook preBuild

      # Package without platform makers.
      NODE_ENV=production npm exec -- electron-forge package

      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall

      app_dir=$(echo out/BakaMusic-linux-*)
      [[ -d $app_dir ]]

      mkdir -p $out/lib/bakamusic
      cp -r "$app_dir/resources" $out/lib/bakamusic/resources
      # Install the fuse-configured Electron binary.
      install -Dm755 "$app_dir/BakaMusic" $out/lib/bakamusic/BakaMusic

      # Link unchanged Electron runtime files back to nixpkgs.
      for entry in ${electronPkg.dist}/*; do
        base=$(basename "$entry")
        case $base in
          electron | resources) continue ;;
        esac
        ln -s "$entry" "$out/lib/bakamusic/$base"
      done

      install -Dm644 res/logo.png $out/share/icons/hicolor/512x512/apps/bakamusic.png
      install -Dm644 ${desktopFile} $out/share/applications/bakamusic.desktop

      runHook postInstall
    '';

    # Apply GApp arguments manually below.
    dontWrapGApps = true;

    # Recreate nixpkgs Electron wrapper settings for GTK, GSettings and the Chromium sandbox helper.
    preFixup = ''
      # Use a shell wrapper after wrapGAppsHook3 populates runtime arguments.
      makeShellWrapper $out/lib/bakamusic/BakaMusic $out/bin/bakamusic \
        "''${gappsWrapperArgs[@]}" \
        --add-flags "\''${NIXOS_OZONE_WL:+--ozone-platform-hint=auto --enable-features=WaylandWindowDecorations --enable-wayland-ime}" \
        --set CHROME_DEVEL_SANDBOX $out/lib/bakamusic/chrome-sandbox \
        --prefix PATH : ${lib.makeBinPath [xdg-utils xprop xwininfo]} \
        --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [stdenv.cc.cc.lib]}
    '';

    # Re-inject GPU and GStreamer paths stripped by the Electron host's allowlisted child env
    postFixup = ''
      runtime_bin=$out/lib/bakamusic/resources/res/.service/plugin-v2/linux-${electronArch}/baka-plugin-runtime
      rm "$runtime_bin"
      makeBinaryWrapper ${pluginRuntime}/bin/baka-plugin-runtime "$runtime_bin" \
        --prefix LD_LIBRARY_PATH : "${addDriverRunpath.driverLink}/lib:${lib.makeLibraryPath videoRuntimeLibraries}" \
        --prefix GST_PLUGIN_SYSTEM_PATH_1_0 : "${lib.makeSearchPathOutput "lib" "lib/gstreamer-1.0" gstPlugins}"
    '';

    doInstallCheck = true;
    installCheckPhase = ''
      runHook preInstallCheck

      # Report each silent assertion failure.
      assert() {
        local description=$1
        shift
        if ! "$@"; then
          echo "installCheck: $description" >&2
          exit 1
        fi
      }

      resources=$out/lib/bakamusic/resources

      assert 'the launcher binary is missing' test -x $out/lib/bakamusic/BakaMusic
      assert 'app.asar is missing' test -f $resources/app.asar

      # Verify the sandbox helper and wrapper variable together.
      assert 'the chrome-sandbox helper is missing' test -x $out/lib/bakamusic/chrome-sandbox
      assert 'the wrapper does not set CHROME_DEVEL_SANDBOX' \
        grep -q "CHROME_DEVEL_SANDBOX=.*$out/lib/bakamusic/chrome-sandbox" $out/bin/bakamusic

      # Verify GSettings schemas reached the wrapper.
      assert 'the wrapper carries no GSettings schemas' \
        grep -q 'gsettings-schemas' $out/bin/bakamusic

      assert 'the desktop entry does not exec bakamusic' \
        grep -q "Exec=bakamusic" $out/share/applications/bakamusic.desktop
      assert 'the icon is missing' test -f $out/share/icons/hicolor/512x512/apps/bakamusic.png

      # Verify the Rust media/plugin runtime wrapper and retired path exclusions
      runtime_dir=$resources/res/.service/plugin-v2/linux-${electronArch}
      assert 'baka-plugin-runtime is missing' test -x "$runtime_dir/baka-plugin-runtime"
      assert 'plugin runtime metadata is missing' grep -q '"rust-quickjs-v2"' "$runtime_dir/runtime.json"
      assert 'plugin runtime wrapper misses GStreamer plugins' \
        grep -aqF 'GST_PLUGIN_SYSTEM_PATH_1_0' "$runtime_dir/baka-plugin-runtime"
      assert 'retired mpv runtime was packaged' test ! -e "$resources/res/.runtime/mpv"
      assert 'retired native service directory was packaged' test ! -e "$resources/res/.service/native"

      node scripts/package-security-smoke.cjs
      node scripts/plugin-runtime-smoke.cjs --binary "$runtime_dir/baka-plugin-runtime"
      node scripts/metadata-runtime-smoke.cjs --binary "$runtime_dir/baka-plugin-runtime"

      # Compare koffi dependencies because fixup changes its bytes.
      koffi_node=$(find $resources/app.asar.unpacked -path "*@koromix/koffi-linux-*/linux_*/koffi.node" | head -n 1)
      assert 'the packaged koffi native module is missing' test -n "$koffi_node"
      assert 'the packaged koffi module is not the one built from source' \
        cmp -s <(patchelf --print-needed "$koffi_node") \
        <(patchelf --print-needed ${koffi}/lib/koffi/${koffiTriplet}/koffi.node)

      # Verify the source-built sharp module.
      sharp_node=$(find $resources/app.asar.unpacked -path "*@img/sharp-linux-*/sharp.node" | head -n 1)
      assert 'the packaged sharp native module is missing' test -n "$sharp_node"
      # libvips lives in the library output, not the default bin output.
      assert "sharp is not linked against ${lib.getLib vips}" \
        grep -qF "${lib.getLib vips}" <(patchelf --print-rpath "$sharp_node")

      runHook postInstallCheck
    '';

    meta = {
      description = "Plugin-based, customizable, ad-free music player";
      homepage = "https://github.com/Zencok/BakaMusic";
      changelog = "https://github.com/Zencok/BakaMusic/releases/tag/v${version}";
      license = lib.licenses.agpl3Only;
      mainProgram = "bakamusic";
      maintainers = [
        {
          name = "mzwing";
        }
      ];
      # aarch64-linux is paused until Hydra publishes current Electron binaries
      platforms = [
        "x86_64-linux"
      ];
      # Source tree vendors a Windows-only TaskbarThumbnailManager.node addon
      sourceProvenance = with lib.sourceTypes; [
        fromSource
        binaryNativeCode
      ];
    };
  }
