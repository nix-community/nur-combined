{
  lib,
  stdenv,
  fetchFromGitHub,
  nix-update,
  writeShellApplication,
}:

stdenv.mkDerivation (
  {
    pname = "downright";
    version = "1.0.29-unstable-2026-12-02";

    src = fetchFromGitHub {
      owner = "ezzy1630";
      repo = "Downright";
      rev = "0ffaef8cd57de220685ef27c4dc5d878f270b05a";
      hash = "sha256-vQ1nDMHMFbdywya0etwEVoUMgW7+8zpQhPt6LuBYrJ8=";
    };

    patches = [
      ./bundle-quicklook.patch
      ./quicklook-package-identity.patch
    ];
    postPatch = ''
      substituteInPlace Scripts/select-toolchain.sh \
        --replace-fail 'swift package dump-package' 'swift package --disable-sandbox dump-package'
      for script in Scripts/bundle-app.sh Scripts/bundle-quicklook.sh Scripts/check.sh Scripts/build-universal-product.sh; do
        substituteInPlace "$script" \
          --replace-fail 'swift build ' 'swift build --disable-sandbox '
      done

      substituteInPlace Scripts/bundle-app.sh \
        --replace-fail 'for bundle in "$BIN_DIR"/*.bundle; do' 'for bundle in $(find "$ROOT/$SCRATCH/out/Products/Release" -mindepth 1 -maxdepth 1 -type d -name "*.bundle"); do'
      substituteInPlace Scripts/bundle-app.sh \
        --replace-fail '    cp -R "$bundle" "$RESOURCES/"' \
        '    destination="$RESOURCES/$(basename "$bundle")"
      case "$(basename "$bundle")" in
        *_MarkdownRender.bundle) destination="$RESOURCES/Downright_MarkdownRender.bundle" ;;
        *_SwiftMath.bundle) destination="$RESOURCES/SwiftMath_SwiftMath.bundle" ;;
        *_PlantUMLRuntime.bundle) destination="$RESOURCES/Downright_PlantUMLRuntime.bundle" ;;
      esac
      cp -R "$bundle" "$destination"
      if [ -d "$bundle/Contents/Resources" ]; then
        cp -R "$bundle/Contents/Resources/." "$destination/"
      fi'

      substituteInPlace Scripts/bundle-quicklook.sh \
        --replace-fail '    for bundle in "$HELPER_BIN"/*.bundle; do' 'for bundle in $(find "$HELPER/.build/out/Products/Release" -mindepth 1 -maxdepth 1 -type d -name "*.bundle"); do'
      substituteInPlace Scripts/bundle-quicklook.sh \
        --replace-fail '        cp -R "$bundle" "$appex/"' \
        '        destination="$appex/$(basename "$bundle")"
      case "$(basename "$bundle")" in
        *_MarkdownRender.bundle) destination="$appex/Downright_MarkdownRender.bundle" ;;
        *_SwiftMath.bundle) destination="$appex/SwiftMath_SwiftMath.bundle" ;;
        *_PlantUMLRuntime.bundle) destination="$appex/Downright_PlantUMLRuntime.bundle" ;;
      esac
      cp -R "$bundle" "$destination"
      if [ -d "$bundle/Contents/Resources" ]; then
        cp -R "$bundle/Contents/Resources/." "$destination/"
      fi'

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

    passthru.updateScript = writeShellApplication {
      name = "update-downright";
      runtimeInputs = [ nix-update ];
      text = ''
        package=by-name/do/downright/package.nix
        backup=$(mktemp)
        cp "$package" "$backup"

        if ! nix-update --version=branch downright "$@"; then
          cp "$backup" "$package"
          rm -f "$backup"
          exit 1
        fi

        sed -i "" -E \
          's/(version = ")(0|auto-[0-9a-f]+)-unstable-([0-9]{4}-[0-9]{2}-[0-9]{2})";/\11.0.29-unstable-\3";/' \
          "$package"
        rm -f "$backup"
      '';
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
