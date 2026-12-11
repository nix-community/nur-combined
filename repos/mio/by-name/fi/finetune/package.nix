{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  writableTmpDirAsHomeHook,
  writeShellApplication,
  nix-update-script,
}:

let
  xcodeSandbox = import ../../../shared/xcode-sandbox.nix;
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "finetune";
  version = "1.9.0";

  src = fetchFromGitHub {
    owner = "ronitsingh10";
    repo = "FineTune";
    tag = "v${finalAttrs.version}";
    hash = "sha256-jdjsNgBhY++yXzgzTg0WIk5OKiFhBi7uW85NF6PfzAU=";
  };

  passthru = {
    spmDeps = stdenvNoCC.mkDerivation {
      pname = "${finalAttrs.pname}-spm-deps";
      inherit (finalAttrs) version src;

      outputHashMode = "recursive";
      outputHash = "sha256-bJa+zO0mIrqn1aUp05SwnzSNfV5YEQn/yP/rTuq00VE=";

      nativeBuildInputs = [ writableTmpDirAsHomeHook ];
      sandboxProfile = xcodeSandbox.base;

      buildCommand = ''
        ${xcodeSandbox.developerDir}
        export CFFIXED_USER_HOME=$HOME
        export GIT_CONFIG_COUNT=1
        export GIT_CONFIG_KEY_0=core.autocrlf
        export GIT_CONFIG_VALUE_0=false

        cp -a "$src" src
        chmod -R u+w src
        cd src

        mkdir -p "$out"
        env PATH="$DEVELOPER_DIR/usr/bin:/usr/bin:/bin:/usr/sbin:/sbin:$PATH" \
          xcodebuild -resolvePackageDependencies \
            -project FineTune.xcodeproj \
            -scheme FineTune \
            -clonedSourcePackagesDirPath "$out" \
            -derivedDataPath "$TMPDIR/derived" \
            -IDEPackageSupportDisableManifestSandbox=YES \
            -IDEPackageSupportDisablePluginExecutionSandbox=YES

        rm -rf "$out/repositories"
        find "$out" -name .git -print0 | xargs -0 rm -rf
        find "$out" -type d -name xcuserdata -print0 | xargs -0 rm -rf
        substituteInPlace "$out/workspace-state.json" \
          --replace-fail "$out" '@SPM@'
      '';
    };

    updateScript = writeShellApplication {
      name = "update-finetune";
      text = ''
        export UPDATE_NIX_ATTR_PATH="finetune"
        exec ${
          lib.escapeShellArgs (nix-update-script {
            extraArgs = [
              "--subpackage"
              "spmDeps"
            ];
          })
        } "$@"
      '';
    };
  };

  nativeBuildInputs = [ writableTmpDirAsHomeHook ];
  sandboxProfile = xcodeSandbox.base;
  dontFixup = true;

  buildPhase = ''
    runHook preBuild
    ${xcodeSandbox.env}

    mkdir -p build/swiftpm
    cp -a ${finalAttrs.passthru.spmDeps}/. build/swiftpm/
    chmod -R u+w build/swiftpm
    substituteInPlace build/swiftpm/workspace-state.json \
      --replace-fail '@SPM@' "$PWD/build/swiftpm"

    env PATH="$DEVELOPER_DIR/usr/bin:/usr/bin:/bin:/usr/sbin:/sbin:$PATH" \
      xcodebuild \
        -project FineTune.xcodeproj \
        -scheme FineTune \
        -configuration Release \
        -jobs 2 \
        -destination 'generic/platform=macOS' \
        -derivedDataPath build \
        -clonedSourcePackagesDirPath build/swiftpm \
        -disableAutomaticPackageResolution \
        -onlyUsePackageVersionsFromResolvedFile \
        -IDEPackageSupportDisableManifestSandbox=YES \
        -IDEPackageSupportDisablePluginExecutionSandbox=YES \
        CODE_SIGN_IDENTITY="-" \
        CODE_SIGNING_REQUIRED=NO \
        CODE_SIGNING_ALLOWED=NO \
        ARCHS=${stdenvNoCC.hostPlatform.darwinArch} \
        ONLY_ACTIVE_ARCH=YES \
        ENABLE_USER_SCRIPT_SANDBOXING=NO \
        ENABLE_CODE_COVERAGE=NO \
        CLANG_COVERAGE_MAPPING=NO \
        CLANG_ENABLE_CODE_COVERAGE=NO \
        'OTHER_SWIFT_FLAGS=$(inherited) -Xfrontend -disable-sandbox' \
        build
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/Applications" "$out/bin"
    cp -R build/Build/Products/Release/FineTune.app "$out/Applications/"
    ln -s "$out/Applications/FineTune.app/Contents/MacOS/FineTune" "$out/bin/finetune"
    runHook postInstall
  '';

  meta = {
    description = "Menu bar audio mixer with per app volume, routing, and equalization";
    homepage = "https://github.com/ronitsingh10/FineTune";
    license = lib.licenses.gpl3Only;
    mainProgram = "finetune";
    platforms = lib.platforms.darwin;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    hydraPlatforms = [ ];
  };

  __noChroot = stdenvNoCC.hostPlatform.isDarwin;
})
