{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  fetchurl,
  makeBinaryWrapper,
  unzip,
  cacert,
  curl,
  nix,
  python3,
  git,
  gnugrep,
  gnused,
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
  version = "1.220.0-904+macos";

  src = fetchFromGitHub {
    owner = "duckduckgo";
    repo = "apple-browsers";
    rev = "1.220.0-904+macos";
    hash = "sha256-5g8Vce2AHYlEr/5+YtFCxrmDVLHaxjoG4CtqwzItGz0=";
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
      curl
      nix
      python3
      git
      gnugrep
      gnused
    ];
    text = ''
      export SSL_CERT_FILE="${cacert}/etc/ssl/certs/ca-bundle.crt"
      cd "$(git rev-parse --show-toplevel)"
      package=by-name/du/duckduckgo-browser/package.nix
      tag=$(curl --fail --silent --show-error \
        'https://github.com/duckduckgo/apple-browsers/releases.atom' \
        | grep -oE '<title>[^<]+\+macos</title>' \
        | head -n 1 \
        | sed -E 's#<title>(.*)</title>#\1#')
      if [ -z "$tag" ] || [ "$tag" = null ]; then
        echo "error: no macOS release tag found" >&2
        exit 1
      fi
      encoded_tag=$(printf '%s' "$tag" | sed 's/+/%2B/g')
      nix32=$(nix-prefetch-url --unpack \
        "https://github.com/duckduckgo/apple-browsers/archive/refs/tags/$encoded_tag.tar.gz")
      hash=$(nix hash convert --hash-algo sha256 --from nix32 --to sri "$nix32")
      python3 - "$package" "$tag" "$hash" <<'PY'
      from pathlib import Path
      import re
      import sys

      package, tag, hash_value = sys.argv[1:]
      path = Path(package)
      content = path.read_text()
      content = re.sub(r'(?m)^  version = "[^"]+";', f'  version = "{tag}";', content, count=1)
      start = content.index("  src = fetchFromGitHub {")
      end = content.index("  };", start)
      source = content[start:end]
      source = re.sub(r'(?m)^    rev = "[^"]+";', f'    rev = "{tag}";', source, count=1)
      source = re.sub(r'(?m)^    hash = "sha256-[^"]+";', f'    hash = "{hash_value}";', source, count=1)
      path.write_text(content[:start] + source + content[end:])
      PY
      grep -Fq "  version = \"$tag\";" "$package"
      grep -Fq "    rev = \"$tag\";" "$package"
      grep -Fq "    hash = \"$hash\";" "$package"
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
