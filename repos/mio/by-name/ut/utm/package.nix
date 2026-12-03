{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  fetchurl,
  unzip,
  writableTmpDirAsHomeHook,
  writeShellApplication,
  python3,
  nix,
  nix-update,
  git,
  cacert,
}:

# UTM cannot be compiled without a sysroot of prebuilt native dependencies
# (QEMU, SPICE, GStreamer, ...) staged at the repository root. Upstream builds
# that sysroot in CI and publishes it as the `Sysroot-macos-universal` artifact
# of the tag's build run; downloading an artifact needs a GitHub login, so it is
# fetched through nightly.link, which mirrors public artifacts. The artifact
# expires 90 days after the run, so re-run the update script to move to a newer
# run before then.
#
# UTM 5.0.6 and later import AccessoryAccess and DiskImageKit from the macOS 27 SDK.
let
  # Host Xcode; see shared/xcode-sandbox.nix. The bundled CocoaSpice renderer
  # compiles a Metal shader, which needs the separately downloaded Metal
  # toolchain.
  xcodeSandbox = import ../../../shared/xcode-sandbox.nix;

  # Build run of the v5.0.9-2 tag, also used by update.py to move the sysroot.
  sysrootRun = "44272292460";

  sysroot = fetchurl {
    name = "utm-sysroot-macOS.zip";
    url = "https://nightly.link/utmapp/UTM/actions/runs/${sysrootRun}/Sysroot-macos-universal.zip";
    hash = "sha256-hyNlmz5QfBkwAnGyRkPYGbzwvAmF/SgidT99SYijkcg=";
  };

  arch = stdenvNoCC.hostPlatform.darwinArch;

in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "utm";
  version = "5.0.9-2";

  src = fetchFromGitHub {
    owner = "utmapp";
    repo = "UTM";
    rev = "v${finalAttrs.version}";
    hash = "sha256-XIvcrH0zGnArp6uZvbBWfCY7Nvr2ptQ6L1yH1GB4rsw=";
  };

  passthru = {
    # Upstream resolves its Swift packages over the network. Fetch them once
    # here (a fixed-output derivation has network access) and point the build
    # at the checkout, like compositor does.
    spmDeps = stdenvNoCC.mkDerivation {
      pname = "${finalAttrs.pname}-spm-deps";
      inherit (finalAttrs) version src;

      outputHashMode = "recursive";
      outputHash = "sha256-zF0tPQCYaFz4sGT/8FHuQFMRQvVOqx7xFQ1JOkO80+8=";

      nativeBuildInputs = [ writableTmpDirAsHomeHook ];

      sandboxProfile = xcodeSandbox.base;

      buildCommand = ''
        export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
        export CFFIXED_USER_HOME=$HOME

        cp -a "$src" source
        chmod -R u+w source
        cd source
        mkdir -p "$out"

        env PATH="$DEVELOPER_DIR/usr/bin:/usr/bin:/bin:/usr/sbin:/sbin''${PATH:+:$PATH}" \
          xcodebuild -resolvePackageDependencies \
            -project UTM.xcodeproj \
            -scheme macOS \
            -clonedSourcePackagesDirPath "$out" \
            -derivedDataPath "$TMPDIR/derived" \
            -onlyUsePackageVersionsFromResolvedFile \
            -IDEPackageSupportDisableManifestSandbox=YES \
            -IDEPackageSupportDisablePluginExecutionSandbox=YES

        rm -rf "$out/repositories"
        find "$out" -name .git -print0 | xargs -0 rm -rf
        find "$out" -type d -name xcuserdata -print0 | xargs -0 rm -rf
      '';
    };

    updateScript = writeShellApplication {
      name = "update-utm";
      runtimeInputs = [
        python3
        nix
        nix-update
        git
        cacert
      ];
      text = ''
        export UPDATE_NIX_ATTR_PATH="utm"
        export SSL_CERT_FILE="${cacert}/etc/ssl/certs/ca-bundle.crt"
        exec ${python3}/bin/python3 ${./update.py} "$@"
      '';
    };
  };

  nativeBuildInputs = [
    unzip
    writableTmpDirAsHomeHook
  ];

  # Xcode and hdiutil need to reach the host's toolchain and disk-image
  # services, which the Nix sandbox blocks. Everything that matters is pinned
  # above (source, sysroot, Swift packages); turn the sandbox off on darwin
  # like kiwix-apple does rather than rewriting upstream's build script.
  __noChroot = stdenvNoCC.hostPlatform.isDarwin;

  # Xcode ad-hoc signs the app and its embedded frameworks and the fixup phase
  # would strip them, invalidating those signatures. Keep the bundle as built.
  dontFixup = true;

  # Resolve Swift packages from the pinned checkout instead of the network.
  # Xcode's script sandbox cannot run inside the Nix build sandbox, so turn it
  # off; the build still has no network access.
  postPatch = ''
    substituteInPlace Scripts/build_utm.sh \
      --replace-fail \
        'CODE_SIGNING_ALLOWED=NO' \
        'CODE_SIGNING_ALLOWED=NO ENABLE_USER_SCRIPT_SANDBOXING=NO OTHER_SWIFT_FLAGS="-Xfrontend -disable-sandbox"' \
      --replace-fail 'xcodebuild archive' \
        'xcodebuild -clonedSourcePackagesDirPath "$PWD/spm" -disableAutomaticPackageResolution -onlyUsePackageVersionsFromResolvedFile -skipMacroValidation -IDEPackageSupportDisableManifestSandbox=YES -IDEPackageSupportDisablePluginExecutionSandbox=YES archive'
  '';

  buildPhase = ''
    runHook preBuild

    ${xcodeSandbox.envWithPath}

    unzip -q ${sysroot}
    tar xzf sysroot.tgz
    rm sysroot.tgz
    # The sysroot is universal; build_utm.sh looks for the host architecture's
    # directory name. Rename it rather than symlink it: Xcode's script sandbox
    # resolves symlinks and would not declare the real path as an input.
    mv sysroot-macOS-arm64_x86_64 "sysroot-macOS-${arch}"

    mkdir -p spm
    cp -a ${finalAttrs.passthru.spmDeps}/. spm/
    chmod -R u+w spm

    # The Metal toolchain is attached as a disk image and would otherwise keep
    # the build directory from being deleted.
    ${xcodeSandbox.detachMetalToolchain}
    trap 'detach_metal_toolchain' EXIT

    ./Scripts/build_utm.sh -k macosx -s macOS -a "${arch}" -o "$PWD/UTM-out"

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/Applications" "$out/bin"
    cp -R UTM-out.xcarchive/Products/Applications/UTM.app "$out/Applications/"
    ln -s ../Applications/UTM.app/Contents/MacOS/UTM "$out/bin/utm"
    ln -s ../Applications/UTM.app/Contents/MacOS/utmctl "$out/bin/utmctl"

    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck

    app="$out/Applications/UTM.app"
    test -x "$app/Contents/MacOS/UTM"
    test -x "$app/Contents/MacOS/utmctl"
    test "$(/usr/bin/plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")" = "${builtins.head (lib.splitString "-" finalAttrs.version)}"
    /usr/bin/plutil -lint "$app/Contents/Info.plist"
    /usr/bin/codesign --verify --deep --strict "$app"

    runHook postInstallCheck
  '';

  meta = {
    description = "Emulator and virtualizer for macOS";
    homepage = "https://mac.getutm.app/";
    downloadPage = "https://github.com/utmapp/UTM/releases";
    changelog = "https://github.com/utmapp/UTM/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.asl20;
    platforms = lib.platforms.darwin;
    sourceProvenance = with lib.sourceTypes; [
      fromSource
      binaryNativeCode # QEMU/SPICE/GStreamer sysroot from upstream CI
    ];
    mainProgram = "utm";
    # Building needs the host Xcode and its Metal toolchain, which no Nix
    # builder provides.
    hydraPlatforms = [ ];
  };
})
