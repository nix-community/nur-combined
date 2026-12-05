{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  fetchzip,
  fetchurl,
  rustPlatform,
  cargo,
  rustc,
  python3,
  perl,
  cmake,
  ninja,
  openssl,
  zlib,
  autoconf,
  libtool,
  automake,
  yasm,
  nasm,
  pkg-config,
  meson,
  zstd,
  writableTmpDirAsHomeHook,
  writeShellApplication,
  git,
  nix-update,
}:

let
  version = "13.1.0-unstable-2026-12-03";
  rev = "098396daad7ba81619a4bd64d920c0791a2c7dc3";
  novaRev = "3401c7eb7bc228abc7bf28b555b790f35a01ec7a";

  arch = stdenvNoCC.hostPlatform.darwinArch;
  rustTarget = stdenvNoCC.hostPlatform.rust.rustcTarget;
  foreignRustTarget = if arch == "arm64" then "x86_64-apple-darwin" else "aarch64-apple-darwin";
  leanRelease =
    if arch == "arm64" then
      {
        platform = "darwin_aarch64";
        hash = "sha256-ZfIqTwR3OOx0JmezJH6Daobr8G6rwSZVw97gBjfjeGY=";
      }
    else
      {
        platform = "darwin";
        hash = "sha256-wv7nAlBETkbBEGonvd/vlI0eVj7vQx6qwFu5RrL3PTo=";
      };

  # Xcode is supplied by the host, like nixpkgs' macvim; see
  # shared/xcode-sandbox.nix.
  xcodeSandbox = import ../../../shared/xcode-sandbox.nix;
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "telegram-mac";
  inherit version;

  src = fetchFromGitHub {
    owner = "TelegramMessenger";
    repo = "telegram-macos";
    inherit rev;
    hash = "sha256-Y86iN4qPsEoF8iaW9F1iO7nC45sG6JZLHr2mJ5LGjp8=";
    # The widget submodules are referenced from the SwiftPM manifests, so they
    # have to be resolved before fetchgit removes all Git metadata.
    postCheckout = ''
      cd "$out"
      export GIT_CONFIG_COUNT=3
      export GIT_CONFIG_KEY_0=url.https://github.com/.insteadOf
      export GIT_CONFIG_VALUE_0=git@github.com:
      export GIT_CONFIG_KEY_1=url.https://github.com/TelegramMessenger/Telegram-iOS.insteadOf
      export GIT_CONFIG_VALUE_1=git@gitlab.com:peter-iakovlev/telegram-ios
      export GIT_CONFIG_KEY_2=url.https://github.com/TelegramMessenger/tgcalls.insteadOf
      export GIT_CONFIG_VALUE_2=git@gitlab.com:peter-iakovlev/tgcalls
      git submodule update --init --recursive --depth 1
    '';
  };

  leanToolchain = fetchurl {
    name = "lean-4.34.1-${leanRelease.platform}.tar.zst";
    url = "https://github.com/leanprover/lean4/releases/download/v4.34.1/lean-4.34.1-${leanRelease.platform}.tar.zst";
    inherit (leanRelease) hash;
  };

  tinylidSrc = fetchFromGitHub {
    owner = "dkaraush";
    repo = "tinylid";
    rev = "68b7c9df54c457ace0e001d5edc4e6729984affa";
    hash = "sha256-GSwon6n4GZjJizn17R/P+11YFVdjhQzVBTvjODPmoJg=";
  };

  ffmpegSrc = fetchzip {
    name = "ffmpeg-8.1.2-source";
    url = "https://ffmpeg.org/releases/ffmpeg-8.1.2.tar.xz";
    hash = "sha256-WEavSLtYdrKrYN5u+kUcWApDWHDLsaNxbOjwN9ma8TQ=";
  };

  openh264Src = fetchFromGitHub {
    owner = "cisco";
    repo = "openh264";
    tag = "v2.4.1";
    hash = "sha256-ai7lcGcQQqpsLGSwHkSs7YAoEfGCIbxdClO6JpGA+MI=";
  };

  opensslSrc = fetchFromGitHub {
    owner = "openssl";
    repo = "openssl";
    tag = "OpenSSL_1_1_1s";
    hash = "sha256-HPiUGzF9j9TS5nr0tqg01EZuN6upO1FblbbKmDp2GJo=";
  };

  # Vendor the union of the app libraries and the wallet binding generators.
  # Their independent lockfiles can resolve different versions of the same crate.
  cargoDeps = rustPlatform.fetchCargoVendor {
    name = "telegram-mac-${version}-deps";
    inherit (finalAttrs) src;
    nativeBuildInputs = [ python3 ];
    postPatch = ''
      python3 ${./files/merge-cargo-locks.py} \
        submodules/telegram-ios/third-party/wallet-engine/wallet-engine/Cargo.lock \
        submodules/telegram-ios/third-party/wallet-engine/wallet-engine/xtask/Cargo.lock \
        submodules/telegram-ios/third-party/wallet-engine/wallet-engine/bindgen/apple/Cargo.lock \
        submodules/telegram-ios/third-party/mtproto-engine/Cargo.lock \
        submodules/tlottie/Cargo.lock \
        submodules/nova/Cargo.lock > Cargo.lock
    '';
    hash = "sha256-fMj6hxdYl03wV7FaFiOpleAQFWMz0YNHdUOOGPN4qqk=";
  };

  nativeBuildInputs = [
    cargo
    rustc
    python3
    perl
    cmake
    ninja
    openssl
    zlib
    autoconf
    libtool
    automake
    yasm
    nasm
    pkg-config
    meson
    zstd
    writableTmpDirAsHomeHook
  ];

  sandboxProfile = xcodeSandbox.withMetalToolchain;
  dontUseCmakeConfigure = true;
  dontUseMesonConfigure = true;
  dontFixup = true; # Preserve the Xcode bundle layout and ad-hoc signatures.

  postPatch = ''
            substituteInPlace scripts/xcode27.sh \
              --replace-fail '    update relax_telegram_core_warnings "$TELEGRAM_CORE_MANIFEST"' '    : # TelegramCore manifest has a newer multiline layout'
            substituteInPlace submodules/telegram-ios/submodules/TelegramCore/Package.swift \
              --replace-fail '.unsafeFlags(["-warnings-as-errors"]),' \
                '.unsafeFlags(["-warnings-as-errors", "-Wwarning", "ImplicitStrongCapture"]),'
            bash scripts/xcode27.sh apply
            # Nix manages updates; disable every entry point, including Settings.
            substituteInPlace Telegram-Mac/updater/AppUpdateViewController.swift \
              --replace-fail 'func updater_resetWithUpdaterSource(_ source: UpdaterSource, force: Bool = true) {' \
                'func updater_resetWithUpdaterSource(_ source: UpdaterSource, force: Bool = true) { return;'

            substituteInPlace core-xprojects/OpenH264/OpenH264/build.sh \
              --replace-fail 'git clone -b v2.4.1 https://github.com/cisco/openh264.git ''${BUILD_DIR}/openh264' \
                'cp -R "${finalAttrs.openh264Src}" "''${BUILD_DIR}/openh264" && chmod -R u+w "''${BUILD_DIR}/openh264"'

            substituteInPlace core-xprojects/openssl/OpenSSLEncryption/build.sh \
              --replace-fail 'git clone -b OpenSSL_1_1_1-stable https://github.com/openssl/openssl build/''${NAME}' \
                'cp -R "${finalAttrs.opensslSrc}" "build/''${NAME}" && chmod -R u+w "build/''${NAME}"'

            # Copy the header contents with GNU cp, matching upstream's BSD cp layout.
            # framework-inputs.sh and the Opus/FFmpeg bindings require opus/opus.h.
            substituteInPlace core-xprojects/libopus/libopus/build.sh \
              --replace-fail 'cp -a ''${SOURCE_DIR}/include/ ''${OUT_DIR}/libopus/include/opus' \
                'cp -a "''${SOURCE_DIR}/include/." "''${OUT_DIR}/libopus/include/opus/"'
            substituteInPlace core-xprojects/libopus/libopus/build.sh \
              --replace-fail 'cp -a ''${SOURCE_DIR}/include/ ''${OUT_DIR}/libopus/webrtc/third_party/opus/src/include' \
                'cp -a "''${SOURCE_DIR}/include/." "''${OUT_DIR}/libopus/webrtc/third_party/opus/src/include/"'

            # These scripts expect BSD cp semantics (copy directory contents).
            substituteInPlace core-xprojects/webrtc/webrtc/build.sh \
              --replace-fail 'git -C "$SOURCE_DIR" ls-files -z | rsync -a -0 --files-from=- "$SOURCE_DIR" "$BUILD_DIR"' \
                'rsync -a "$SOURCE_DIR"/ "$BUILD_DIR"/'
            substituteInPlace submodules/nova/safe/embed/build-xcframework.sh \
              --replace-fail 'COMMIT="$(git rev-parse --short=12 HEAD)"' \
                'COMMIT="''${NOVA_EMBED_COMMIT:-$(git rev-parse --short=12 HEAD)}"' \
              --replace-fail 'if [ -n "$(git status --porcelain -- nova_vm nova_embed nova_embed_ffi small_string wtf8 regress nova_vm_derive safe/embed Cargo.toml Cargo.lock)" ]; then' \
                'if git rev-parse --is-inside-work-tree >/dev/null 2>&1 && [ -n "$(git status --porcelain -- nova_vm nova_embed nova_embed_ffi small_string wtf8 regress nova_vm_derive safe/embed Cargo.toml Cargo.lock)" ]; then' \
              --replace-fail 'for target in aarch64-apple-darwin x86_64-apple-darwin; do' \
                'for target in ${rustTarget}; do'
            substituteInPlace core-xprojects/Mozjpeg/Mozjpeg/build.sh \
              --replace-fail 'mozjpeg/" "''${BUILD_DIR}build/"' 'mozjpeg/"/. "''${BUILD_DIR}build/"'

            # Xcode's generated workspace target has no Bundle.module accessor for
            # MetalEngine; the Metal library is installed in this named app bundle.
            substituteInPlace scripts/build-on-device-speech.sh \
              --replace-fail '    local stage' '    if [[ -n "''${TELEGRAM_SPEECH_UPSTREAM_DIR:-}" ]]; then
        local source="$TELEGRAM_SPEECH_UPSTREAM_DIR/$name"
        test -d "$source"
        rm -rf "$checkout"
        mkdir -p "$checkout"
        cp -R "$source"/. "$checkout"/
        return
    fi

    local stage'

            substituteInPlace Telegram-Mac/app/AppDelegate.swift \
              --replace-fail '[Postbox.sharedQueue, AccountManager<TelegramAccountManagerTypes>.sharedQueue]' \
                '[Postbox.sharedQueue]'

            substituteInPlace submodules/telegram-ios/submodules/MetalEngine/Sources/MetalEngine.swift \
              --replace-fail 'library = try? device.makeDefaultLibrary(bundle: Bundle.module)' \
                'guard let path = Bundle.main.path(forResource: "MetalEngine_MetalEngine", ofType: "bundle"), let bundle = Bundle(path: path) else { return nil }
    library = try? device.makeDefaultLibrary(bundle: bundle)'
            substituteInPlace packages/CallVideoLayer/Sources/PrivateCallVideoLayer.swift \
              --replace-fail 'device.makeDefaultLibrary(bundle: .module)' \
                'device.makeDefaultLibrary(bundle: Bundle.main)'

            # SceneEffects has no SwiftPM resources of its own. Its shaders are
            # compiled into Telegram's main metallib, so load that bundle explicitly.
            substituteInPlace packages/SceneEffects/Sources/InteractiveDiamond/DiamondRenderer.swift \
              --replace-fail 'makeDefaultLibrary(bundle: .module)' 'makeDefaultLibrary(bundle: Bundle.main)'
            substituteInPlace packages/SceneEffects/Sources/LiquidGlassShapes/LiquidGlassShapesPipelines.swift \
              --replace-fail 'makeDefaultLibrary(bundle: .module)' 'makeDefaultLibrary(bundle: Bundle.main)'

            # SwiftPM sandboxes manifest evaluation with sandbox-exec, which cannot
            # nest inside the build sandbox.
            substituteInPlace submodules/telegram-ios/submodules/TelegramApi/generate-swiftpm.sh \
              --replace-fail 'swift build -c release' 'swift build -c release --disable-sandbox'

            # Build Rust libraries for the Nix host platform rather than downloading a
            # second Rust standard library with rustup to produce universal binaries.
            for script in core-xprojects/{wallet-engine/wallet-engine,mtproto-engine/mtproto-engine,tlottie}/build.sh; do
              substituteInPlace "$script" \
                --replace-fail 'for RUST_TARGET in aarch64-apple-darwin x86_64-apple-darwin' 'for RUST_TARGET in ${rustTarget}'
              sed -i '\|"$BUILD_DIR/lib/${foreignRustTarget}/release/|d' "$script"
            done
            python3 ${./files/fixup-host-arch.py} "${rustTarget}"

            # XCFramework identifiers describe the slices actually built above.
            substituteInPlace scripts/framework-inputs.sh \
              --replace-fail 'macos-arm64_x86_64' 'macos-${arch}'

            mkdir -p submodules/telegram-ios/submodules/ffmpeg/Sources/FFMpeg/ffmpeg-8.1.2
            cp -R ${finalAttrs.ffmpegSrc}/. submodules/telegram-ios/submodules/ffmpeg/Sources/FFMpeg/ffmpeg-8.1.2/
            install -m755 ${./files/ffmpeg-pkg-config} submodules/telegram-ios/submodules/ffmpeg/Sources/FFMpeg/pkg-config

            mkdir -p .cargo
            substitute ${finalAttrs.cargoDeps}/.cargo/config.toml .cargo/config.toml \
              --subst-var-by vendor ${finalAttrs.cargoDeps}

  '';

  buildPhase = ''
    runHook preBuild

    export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
    export PATH="$PATH:$DEVELOPER_DIR/usr/bin:/usr/bin:/bin:/usr/sbin:/sbin"
    export CFFIXED_USER_HOME="$HOME"
    export CMAKE_POLICY_VERSION_MINIMUM=3.5
    export CARGO_NET_OFFLINE=true
    export CARGO_BUILD_JOBS="$NIX_BUILD_CORES"
    export NOVA_EMBED_COMMIT="${"novaRev:0:12"}"

    mkdir -p "$TMPDIR/lean-toolchain"
    tar --use-compress-program=${zstd}/bin/zstd -xf ${finalAttrs.leanToolchain} \
      -C "$TMPDIR/lean-toolchain" --strip-components=1
    export LEAN_TOOLCHAIN="$TMPDIR/lean-toolchain"

    # Prefer BSD ln/tar; upstream scripts use ln -sfh and tar on ZIP archives.
    mkdir -p "$TMPDIR/macos-bin"
    ln -s /bin/ln /usr/bin/tar "$TMPDIR/macos-bin/"
    export PATH="$TMPDIR/macos-bin:$PATH"

    bash scripts/configure_frameworks.sh

    # configure_frameworks regenerates the embedded Sparkle project from its
    # source project, so apply Xcode 27's minimum after framework setup.
    for project in Telegram.xcodeproj/project.pbxproj core-xprojects/Sparkle2/Sparkle.xcodeproj/project.pbxproj; do
      perl -pi -e 's/MACOSX_DEPLOYMENT_TARGET\s*=\s*"?\s*(?:10|11)(?:\.\d+)*\s*"?;/MACOSX_DEPLOYMENT_TARGET = 12.0;/g' "$project"
    done

    source ${./files/find-metal.sh}
    source ${./files/build-metal.sh}

    export TELEGRAM_SPEECH_UPSTREAM_DIR="$TMPDIR/telegram-speech-upstream"
    mkdir -p "$TELEGRAM_SPEECH_UPSTREAM_DIR/tinyasr" "$TELEGRAM_SPEECH_UPSTREAM_DIR/tinylid"
    cp -R core-xprojects/tinyasr/build/source/. "$TELEGRAM_SPEECH_UPSTREAM_DIR/tinyasr"/
    cp -R ${finalAttrs.tinylidSrc}/. "$TELEGRAM_SPEECH_UPSTREAM_DIR/tinylid"/

    xcodebuild -workspace Telegram-Mac.xcworkspace \
      -scheme Telegram \
      -configuration Release \
      -derivedDataPath build \
      -disableAutomaticPackageResolution \
      -IDEPackageSupportDisableManifestSandbox=YES \
      -IDEPackageSupportDisablePluginExecutionSandbox=YES \
      ARCHS=${arch} ONLY_ACTIVE_ARCH=YES MACOSX_DEPLOYMENT_TARGET=12.0 \
      CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO \
      'SWIFT_ACTIVE_COMPILATION_CONDITIONS=$(inherited) STABLE' \
      'OTHER_SWIFT_FLAGS=$(inherited) -disable-sandbox'

    install_metal_libraries build/Build/Products/Release

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/Applications"
    cp -R build/Build/Products/Release/Telegram.app "$out/Applications/"
    /usr/bin/codesign --force --deep --sign - "$out/Applications/Telegram.app"

    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck

    app="$out/Applications/Telegram.app"
    test -x "$app/Contents/MacOS/Telegram"
    /usr/bin/plutil -lint "$app/Contents/Info.plist"
    /usr/bin/codesign --verify --deep --strict "$app"
    for name in MetalEngine_MetalEngine DustLayer_DustLayer CallVideoLayer_CallVideoLayer; do
      test -s "$app/Contents/Resources/$name.bundle/Contents/Resources/default.metallib"
    done

    runHook postInstallCheck
  '';

  passthru.updateScript = writeShellApplication {
    name = "update-telegram-mac";
    runtimeInputs = [
      git
      python3
      nix-update
    ];
    text = ''
      export UPDATE_NIX_ATTR_PATH="telegram-mac"
      exec python3 ${./update.py} "$@"
    '';
  };

  meta = {
    description = "Native Telegram client for macOS";
    homepage = "https://macos.telegram.org/";
    changelog = "https://github.com/TelegramMessenger/telegram-macos/commits/${rev}";
    license = lib.licenses.gpl2Only;
    platforms = lib.platforms.darwin;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    # Requires host Xcode and its separately installed Metal toolchain.
    hydraPlatforms = [ ];
  };
})
