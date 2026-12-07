{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  fetchurl,
  makeBinaryWrapper,
  unzip,
  cacert,
  git,
  gnugrep,
  gnused,
  nix-update,
  writeShellApplication,
}:

let
  # Host Xcode, like the other macOS app packages; see
  # shared/xcode-sandbox.nix.
  xcodeSandbox = import ../../../shared/xcode-sandbox.nix;

  llamaCppArchive = fetchurl {
    url = "https://github.com/ggml-org/llama.cpp/releases/download/b12262/llama-b12262-xcframework.zip";
    hash = "sha256-cEqe3oLPoWHfy0lxOU/89h5MTQ88p60XNVqToPnXcYs=";
  };
in
stdenvNoCC.mkDerivation {
  pname = "duckduckgo-browser";
  version = "0-unstable-2026-12-07";

  src = fetchFromGitHub {
    owner = "duckduckgo";
    repo = "apple-browsers";
    rev = "a9eb80e8dfc1a43ca0f692065b37bf64821f570a";
    hash = "sha256-ThyqxTCgrfifRXPFR3h6rw16SSSPm1wXPaUMUqaxlRE=";
  };

  nativeBuildInputs = [
    makeBinaryWrapper
    unzip
  ];
  patches = [
    ./offline-llama.patch
    ./macos-nix-build.patch
  ];
  sourceRoot = "source";
  dontConfigure = true;
  dontFixup = true;

  passthru.updateScript = writeShellApplication {
    name = "update-duckduckgo-browser";
    runtimeInputs = [
      cacert
      git
      gnugrep
      gnused
      nix-update
    ];
    text = ''
      export UPDATE_NIX_ATTR_PATH="duckduckgo-browser"
      export SSL_CERT_FILE="${cacert}/etc/ssl/certs/ca-bundle.crt"
      cd "$(git rev-parse --show-toplevel)"
      nix-update --version=branch duckduckgo-browser "$@"
      # The package tracks an unreleased commit, but nix-update derives a
      # project version from upstream. Keep the repo's 0-unstable-<date>
      # convention instead of baking upstream's version string in.
      sed -i -E \
        's/^(  version = )"[^"]*-unstable-([0-9]{4}-[0-9]{2}-[0-9]{2})";/\1"0-unstable-\2";/' \
        by-name/du/duckduckgo-browser/package.nix
      grep -q '^  version = "0-unstable-[0-9]\{4\}-[0-9]\{2\}-[0-9]\{2\}";' \
        by-name/du/duckduckgo-browser/package.nix || {
        echo "error: nix-update did not leave a 0-unstable-<date> version" >&2
        exit 1
      }
    '';
  };

  buildPhase = ''
    runHook preBuild
    cd macOS
    export HOME="$TMPDIR/home"
    mkdir -p "$HOME" "$TMPDIR/swiftpm-cache"
    export CFFIXED_USER_HOME="$HOME"
    export CLANG_MODULE_CACHE_PATH="$TMPDIR/clang-module-cache"
    export SWIFTPM_SANDBOX=0
    export XBS_DISABLE_SANDBOXED_BUILDS=1
    export LLAMA_CPP_ARCHIVE=${llamaCppArchive}
    ${xcodeSandbox.developerDir}
    "$DEVELOPER_DIR/usr/bin/xcodebuild" \
      -project DuckDuckGo-macOS.xcodeproj \
      -scheme "macOS Browser" \
      -configuration Release \
      -destination 'generic/platform=macOS' \
      -derivedDataPath "$TMPDIR/DerivedData" \
      -clonedSourcePackagesDirPath "$TMPDIR/swiftpm-cache" \
      -disableAutomaticPackageResolution \
      -onlyUsePackageVersionsFromResolvedFile \
      -IDEPackageSupportDisableManifestSandbox=YES \
      -IDEPackageSupportDisablePluginExecutionSandbox=YES \
      'OTHER_SWIFT_FLAGS=$(inherited) -Xfrontend -disable-sandbox' \
      ARCHS=${stdenvNoCC.hostPlatform.darwinArch} \
      ONLY_ACTIVE_ARCH=YES \
      CODE_SIGNING_ALLOWED=NO \
      build
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/Applications" "$out/bin"
    cp -R "$TMPDIR/DerivedData/Build/Products/Release/DuckDuckGo.app" "$out/Applications/"
    makeBinaryWrapper \
      "$out/Applications/DuckDuckGo.app/Contents/MacOS/DuckDuckGo" \
      "$out/bin/duckduckgo-browser"
    runHook postInstall
  '';

  meta = {
    description = "DuckDuckGo privacy browser for macOS, built from source";
    homepage = "https://github.com/duckduckgo/apple-browsers";
    license = lib.licenses.asl20;
    mainProgram = "duckduckgo-browser";
    platforms = lib.platforms.darwin;
    sourceProvenance = with lib.sourceTypes; [
      fromSource
      binaryNativeCode # llama.cpp xcframework
    ];
    # Needs the host Xcode, which no Nix builder provides.
    hydraPlatforms = [ ];
  };
  __noChroot = stdenvNoCC.hostPlatform.isDarwin;
}
