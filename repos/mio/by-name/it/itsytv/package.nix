{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  writableTmpDirAsHomeHook,
  xcodegen,
  writeShellApplication,
  python3,
  nix,
  nix-update,
  git,
  cacert,
}:

let
  # Builds against the host's Xcode, like launchnext/sentinel; see
  # shared/xcode-sandbox.nix. Upstream's asset catalog is compiled by Xcode,
  # which mounts the separately downloaded Metal toolchain.
  xcodeSandbox = import ../../../shared/xcode-sandbox.nix;

  arch = stdenvNoCC.hostPlatform.darwinArch;

  # The app is a thin UI over the itsytv-core Swift package, which upstream
  # checks out as a sibling directory (project.yml: `path: ../itsytv-core`).
  # There are no core tags after 1.0.0, so pin the newest core commit at the
  # time the app tag was cut; update.py moves this together with the app
  # version.
  coreRev = "0a09f06f5bd52287ae415d7a210eea7e181bbf27";

  coreSrc = fetchFromGitHub {
    owner = "nickustinov";
    repo = "itsytv-core";
    rev = coreRev;
    hash = "sha256-I4XcMPBgFg6mGXd140b8LPfl006CE+pnpuDcq/V3lpI=";
  };
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "itsytv";
  version = "1.11.0";

  src = fetchFromGitHub {
    owner = "nickustinov";
    repo = "itsytv-macos";
    tag = "v${finalAttrs.version}";
    hash = "sha256-FT4lNZPg9t5/H9IY7NNw+W0qphbxI8zkAEsldLO8UME=";
  };

  nativeBuildInputs = [
    writableTmpDirAsHomeHook
    xcodegen
  ];

  sandboxProfile = xcodeSandbox.withMetalToolchain;

  # The app is ad-hoc signed after Xcode builds it. Nix fixup would rewrite
  # Mach-O files and invalidate that signature.
  dontFixup = true;

  buildPhase = ''
    runHook preBuild

    ${xcodeSandbox.envWithPath}

    # Xcode attaches the Metal toolchain as a disk image inside $HOME; detach it
    # on exit so Nix can delete the build directory.
    ${xcodeSandbox.detachMetalToolchain}
    trap detach_metal_toolchain EXIT

    # Lay out the two repositories the way upstream's Xcode project expects.
    mkdir -p work
    cp -a ${finalAttrs.src} work/itsytv-macos
    cp -a ${coreSrc} work/itsytv-core
    chmod -R u+w work
    cd work/itsytv-macos

    # XcodeGen refuses to write its scheme user data without a user name.
    export USER=builder
    xcodegen generate

    mkdir -p build/swiftpm
    cp -a ${finalAttrs.passthru.spmDeps}/. build/swiftpm/
    chmod -R u+w build/swiftpm
    substituteInPlace build/swiftpm/workspace-state.json \
      --replace-fail "__SPM_DEPS_ROOT__" "$PWD/build/swiftpm"

    xcodebuild \
      -project itsytv.xcodeproj \
      -scheme itsytv \
      -configuration Release \
      -derivedDataPath build \
      -clonedSourcePackagesDirPath build/swiftpm \
      -destination "platform=macOS,arch=${arch}" \
      -disableAutomaticPackageResolution \
      -onlyUsePackageVersionsFromResolvedFile \
      -skipPackagePluginValidation \
      -skipMacroValidation \
      -IDEPackageSupportDisableManifestSandbox=YES \
      -IDEPackageSupportDisablePluginExecutionSandbox=YES \
      CODE_SIGNING_ALLOWED=NO \
      CODE_SIGNING_REQUIRED=NO \
      CODE_SIGN_IDENTITY="" \
      CODE_SIGN_STYLE=Manual \
      DEVELOPMENT_TEAM="" \
      PROVISIONING_PROFILE_SPECIFIER="" \
      ENABLE_HARDENED_RUNTIME=YES \
      MARKETING_VERSION=${finalAttrs.version} \
      ARCHS=${arch} \
      ONLY_ACTIVE_ARCH=YES \
      'OTHER_SWIFT_FLAGS=$(inherited) -Xfrontend -disable-sandbox' \
      build

    /usr/bin/codesign --force --deep --timestamp=none --sign - --options runtime \
      --entitlements "$PWD/itsytv/itsytv-direct.entitlements" \
      "$PWD/build/Build/Products/Release/Itsytv.app"

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/Applications" "$out/bin"
    cp -R build/Build/Products/Release/Itsytv.app "$out/Applications/"
    ln -s "$out/Applications/Itsytv.app/Contents/MacOS/Itsytv" "$out/bin/itsytv"

    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck

    app="$out/Applications/Itsytv.app"
    test -x "$app/Contents/MacOS/Itsytv"
    test -d "$app/Contents/Resources/Metadata.appintents"
    test "$(/usr/bin/plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")" = "${finalAttrs.version}"
    /usr/bin/plutil -lint "$app/Contents/Info.plist"
    /usr/bin/codesign --verify --deep --strict "$app"

    runHook postInstallCheck
  '';

  passthru = {
    # Xcode resolves the core package's SwiftPM graph (swift-protobuf,
    # swift-srp, swift-crypto, ...) from the network. Cache the resolved
    # checkouts once here; the app build then resolves offline.
    spmDeps = stdenvNoCC.mkDerivation {
      pname = "${finalAttrs.pname}-spm-deps";
      inherit (finalAttrs) version src;

      outputHashMode = "recursive";
      outputHash = "sha256-KM27510C9f2tKv71vb4O0Gs7xVsBiObWDzgpV1oHU58=";

      nativeBuildInputs = [
        writableTmpDirAsHomeHook
        xcodegen
      ];

      sandboxProfile = xcodeSandbox.base;

      buildCommand = ''
        ${xcodeSandbox.developerDir}
        export CFFIXED_USER_HOME=$HOME
        export GIT_CONFIG_COUNT=1
        export GIT_CONFIG_KEY_0=core.autocrlf
        export GIT_CONFIG_VALUE_0=false

        mkdir -p work
        cp -a "$src" work/itsytv-macos
        cp -a ${coreSrc} work/itsytv-core
        chmod -R u+w work
        cd work/itsytv-macos

        # XcodeGen refuses to write its scheme user data without a user name.
        export USER=builder
        xcodegen generate

        mkdir -p "$out"
        env PATH="$DEVELOPER_DIR/usr/bin:/usr/bin:/bin:/usr/sbin:/sbin:$PATH" \
          xcodebuild -resolvePackageDependencies \
            -project itsytv.xcodeproj \
            -scheme itsytv \
            -clonedSourcePackagesDirPath "$out" \
            -derivedDataPath "$TMPDIR/derived" \
            -IDEPackageSupportDisableManifestSandbox=YES \
            -IDEPackageSupportDisablePluginExecutionSandbox=YES

        rm -rf "$out/repositories"
        find "$out" -name .git -print0 | xargs -0 rm -rf
        find "$out" -type d -name xcuserdata -print0 | xargs -0 rm -rf

        # Xcode can leave an empty marker at the cache root while writing the
        # real workspace state under DerivedData; recover it from there.
        if ! test -s "$out/workspace-state.json"; then
          state=$(find "$TMPDIR/derived" -name workspace-state.json -size +0c -print -quit)
          test -n "$state"
          cp "$state" "$out/workspace-state.json"
        fi

        # Xcode records absolute paths under the store output. A fixed-output
        # derivation must not reference itself, so replace the root with a
        # placeholder that the app build expands after copying the cache.
        substituteInPlace "$out/workspace-state.json" \
          --replace-fail "$out" "__SPM_DEPS_ROOT__"
      '';
    };

    updateScript = writeShellApplication {
      name = "update-itsytv";
      runtimeInputs = [
        python3
        nix
        nix-update
        git
        cacert
      ];
      text = ''
        export UPDATE_NIX_ATTR_PATH="itsytv"
        export SSL_CERT_FILE="${cacert}/etc/ssl/certs/ca-bundle.crt"
        exec ${python3}/bin/python3 ${./update.py} "$@"
      '';
    };
  };

  meta = {
    description = "Apple TV remote in the macOS menu bar";
    longDescription = ''
      Itsytv is a native menu bar app for controlling an Apple TV on the local
      network: d-pad and remote buttons, keyboard navigation, live text input,
      now playing, and an app launcher, over the same Companion Link and
      AirPlay protocols the Siri Remote uses.
    '';
    homepage = "https://github.com/nickustinov/itsytv-macos";
    downloadPage = "https://github.com/nickustinov/itsytv-macos/releases";
    changelog = "https://github.com/nickustinov/itsytv-macos/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mit;
    platforms = lib.platforms.darwin;
    sourceProvenance = with lib.sourceTypes; [ fromSource ];
    mainProgram = "itsytv";
    # Building needs the host Xcode, which no Nix builder provides.
    hydraPlatforms = [ ];
  };
})
