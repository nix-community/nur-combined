{
  lib,
  stdenv,
  fetchFromGitHub,
  nix-update-script,
}:

stdenv.mkDerivation (
  {
    pname = "downright";
    version = "1.0.29-unstable-2026-11-30";

    src = fetchFromGitHub {
      owner = "ezzy1630";
      repo = "Downright";
      rev = "3152145a5920dfbc5ddbff421b97b09c190a230b";
      hash = "sha256-B1f71AcksDrie4cqWEsH8PN3WIR9whV2zVbuMHd3dKg=";
    };

    patches = [
      ./bundle-quicklook.patch
      ./quicklook-package-identity.patch
    ];
    postPatch = ''
      substituteInPlace Scripts/bundle-app.sh \
        --replace-fail 'BUILD="$("$ROOT/Scripts/build-number.sh")"' 'BUILD=10' \
        --replace-fail 'swift build -c' 'swift build --disable-sandbox -c'
      substituteInPlace Scripts/build-universal-product.sh \
        --replace-fail 'swift build --arch' 'swift build --disable-sandbox --arch'
      substituteInPlace Scripts/bundle-quicklook.sh \
        --replace-fail 'swift build --package-path' 'swift build --disable-sandbox --package-path'
    '';
    dontStrip = true;
    dontFixup = true;

    buildPhase = ''
      runHook preBuild
      export PATH="/usr/bin:/bin:$PATH"
      export DEVELOPER_DIR="/Applications/Xcode.app/Contents/Developer"
      export USER=codex
      unset SDKROOT
      export PRODUCTION=0
      export CONFIGURATION=release
      export SCRATCH=".build-main"
      export SWIFTPM_SCRATCH=".build-main"
      export DOWNRIGHT_HOST_BUNDLE_IDENTIFIER=com.ezzy.downright.nix
      mkdir -p "$TMPDIR/home"
      export HOME="$TMPDIR/home"
      export CFFIXED_USER_HOME="$HOME"
      Scripts/bundle-app.sh
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      mkdir -p "$out/Applications"
      cp -R "$SCRATCH/bundle/Downright.app" "$out/Applications/"
      mkdir -p "$out/bin"
      ln -s "$out/Applications/Downright.app/Contents/MacOS/down" "$out/bin/down"
      runHook postInstall
    '';

    passthru.updateScript = nix-update-script {
      extraArgs = [
        "--version-regex"
        "([0-9.]+)"
      ];
    };

    meta = {
      description = "Native Markdown reader and editor for macOS";
      homepage = "https://github.com/ezzy1630/Downright";
      license = lib.licenses.mit;
      platforms = lib.platforms.darwin;
      mainProgram = "down";
    };
  }
  // lib.optionalAttrs stdenv.hostPlatform.isDarwin {
    # Upstream SwiftPM needs the host Xcode toolchain and network access.
    __noChroot = true;
  }
)
