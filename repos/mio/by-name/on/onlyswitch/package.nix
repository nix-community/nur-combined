{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  writableTmpDirAsHomeHook,
  writeShellApplication,
  python3,
  nix,
  nix-update,
  git,
  cacert,
}:

let
  # Host Xcode, same approach as launchy/compositor; see
  # shared/xcode-sandbox.nix. The widget and app icon need the Metal toolchain.
  xcodeSandbox = import ../../../shared/xcode-sandbox.nix;

  arch = stdenvNoCC.hostPlatform.darwinArch;

  prepareSource = ''
    patch -p1 < ${./persistence-local-fallback.patch}
    patch -p1 < ${./remove-update-checker.patch}

    ${python3}/bin/python3 - <<'PY'
    import re
    from pathlib import Path

    root = Path(".")

    manifest = root / "Modules/Package.swift"
    text = manifest.read_text()
    text, count = re.subn(
        r'\n[ \t]*\.package\(url: "https://github\.com/sparkle-project/Sparkle", (?:exact|from): "[^"]+"\),?',
        "",
        text,
        count=1,
    )
    if count != 1:
        raise SystemExit("error: Sparkle dependency not found in Modules/Package.swift")
    text, count = re.subn(
        r'\n[ \t]*\.product\(name: "Sparkle", package: "Sparkle"\),?',
        "",
        text,
        count=1,
    )
    if count != 1:
        raise SystemExit("error: Sparkle product not found in Modules/Package.swift")
    manifest.write_text(text)

    project = root / "OnlySwitch.xcodeproj/project.xcproj"
    text = project.read_text()
    text, count = re.subn(
        r'\n    \}, \{\n      "kind": "remote",\n      "repository": "https://github\.com/sparkle-project/Sparkle",\n      "version": \{\n        "version": "[^"]+",\n      \},\n    \}, \{',
        '\n    }, {',
        text,
        count=1,
    )
    if count != 1:
        raise SystemExit("error: Sparkle package not found in project.xcproj")
    text, count = re.subn(
        r'\n        \}, \{\n          "kind": "script",\n          "name": "Sign Sparkle for Distribution",\n[\s\S]*?\n        \},',
        '\n        },',
        text,
        count=1,
    )
    if count != 1:
        raise SystemExit("error: Sign Sparkle build phase not found in project.xcproj")
    project.write_text(text)

    for name in [
        "Modules/Package.resolved",
        "OnlySwitch.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved",
    ]:
        path = root / name
        text = path.read_text()
        text, count = re.subn(
            r'\n    \{\n      "identity" : "sparkle",\n      "kind" : "remoteSourceControl",\n      "location" : "https://github\.com/sparkle-project/Sparkle",\n      "state" : \{\n        "revision" : "[^"]+",\n        "version" : "[^"]+"\n      \}\n    \},\n',
            '\n',
            text,
            count=1,
        )
        if count != 1:
            raise SystemExit(f"error: Sparkle pin not found in {name}")
        path.write_text(text)
    PY
  '';
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "onlyswitch";
  version = "3.10.3";

  src = fetchFromGitHub {
    owner = "jacklandrin";
    repo = "OnlySwitch";
    rev = "release_${finalAttrs.version}";
    hash = "sha256-nImuTnK0aJiC85jSdcyz6cdR3EU9jL6zFY8WsbTPEVg=";
  };

  nativeBuildInputs = [
    writableTmpDirAsHomeHook
    python3
  ];

  sandboxProfile = xcodeSandbox.withMetalToolchain;

  # Preserve the app bundle, widget, and helper layout.
  dontFixup = true;

  postPatch = prepareSource;

  passthru = {
    # Resolve OnlySwitch's SwiftPM graph once with network access, then reuse
    # the checkouts and binary artifacts in the sandboxed app build.
    spmDeps = stdenvNoCC.mkDerivation {
      pname = "${finalAttrs.pname}-spm-deps";
      inherit (finalAttrs) version src;

      outputHashMode = "recursive";
      outputHash = "sha256-BNO4xyAMRaxiYWjtK0VGplbDwHeth2OhlOujcJ3uvmc=";

      nativeBuildInputs = [
        writableTmpDirAsHomeHook
        python3
      ];

      sandboxProfile = xcodeSandbox.withMetalToolchain;

      buildCommand = ''
        export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
        export CFFIXED_USER_HOME=$HOME
        export GIT_CONFIG_COUNT=1
        export GIT_CONFIG_KEY_0=core.autocrlf
        export GIT_CONFIG_VALUE_0=false

        cp -a "$src" src
        chmod -R u+w src
        cd src

        ${prepareSource}

        mkdir -p "$out"
        env PATH="$DEVELOPER_DIR/usr/bin:/usr/bin:/bin:/usr/sbin:/sbin:$PATH" \
        xcodebuild -resolvePackageDependencies \
          -project OnlySwitch.xcodeproj \
          -scheme OnlySwitch \
          -clonedSourcePackagesDirPath "$out" \
          -derivedDataPath "$TMPDIR/derived" \
          -IDEPackageSupportDisableManifestSandbox=YES \
          -IDEPackageSupportDisablePluginExecutionSandbox=YES

        rm -rf "$out/repositories"
        find "$out" -name .git -print0 | xargs -0 rm -rf
        find "$out" -type d -name xcuserdata -print0 | xargs -0 rm -rf

        # SwiftPM does not keep artifact order stable between resolutions.
        # Sort the arrays before hashing so spmDeps and its updater are
        # reproducible.
        ${python3}/bin/python3 - <<'PY'
        import json
        import os
        from pathlib import Path

        path = Path(os.environ["out"]) / "workspace-state.json"
        data = json.loads(path.read_text())
        object_data = data["object"]
        object_data["artifacts"].sort(
            key=lambda item: (
                item.get("packageRef", {}).get("identity", ""),
                item.get("targetName", ""),
                item.get("path", ""),
            )
        )
        object_data["dependencies"].sort(
            key=lambda item: (
                item.get("packageRef", {}).get("identity", ""),
                item.get("packageRef", {}).get("location", ""),
            )
        )
        if isinstance(object_data.get("prebuilts"), list):
            object_data["prebuilts"].sort(key=lambda item: json.dumps(item, sort_keys=True))
        path.write_text(json.dumps(data, indent=2, sort_keys=True) + "\n")
        PY

        substituteInPlace "$out/workspace-state.json" \
          --replace-fail "$out" '@SPM@'
      '';
    };

    updateScript = writeShellApplication {
      name = "update-onlyswitch";
      runtimeInputs = [
        python3
        nix
        nix-update
        git
        cacert
      ];
      text = ''
        export UPDATE_NIX_ATTR_PATH="onlyswitch"
        export SSL_CERT_FILE="${cacert}/etc/ssl/certs/ca-bundle.crt"
        exec ${python3}/bin/python3 ${./update.py} "$@"
      '';
    };
  };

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
        -project OnlySwitch.xcodeproj \
        -scheme OnlySwitch \
        -configuration Release \
        -destination "platform=macOS,arch=${arch}" \
        -derivedDataPath build \
        -clonedSourcePackagesDirPath build/swiftpm \
        -disableAutomaticPackageResolution \
        -onlyUsePackageVersionsFromResolvedFile \
        -skipMacroValidation \
        -skipPackagePluginValidation \
        -IDEPackageSupportDisableManifestSandbox=YES \
        -IDEPackageSupportDisablePluginExecutionSandbox=YES \
        CODE_SIGNING_ALLOWED=NO \
        CODE_SIGNING_REQUIRED=NO \
        CODE_SIGN_IDENTITY="" \
        DEVELOPMENT_TEAM="" \
        PROVISIONING_PROFILE_SPECIFIER="" \
        ARCHS=${arch} \
        ONLY_ACTIVE_ARCH=YES \
        ENABLE_USER_SCRIPT_SANDBOXING=NO \
        'OTHER_SWIFT_FLAGS=$(inherited) -Xfrontend -disable-sandbox' \
        build

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/Applications" "$out/bin"
    cp -a build/Build/Products/Release/OnlySwitch.app "$out/Applications/"
    app="$out/Applications/OnlySwitch.app"
    /usr/libexec/PlistBuddy -c 'Add :NixUseLocalPersistence bool true' "$app/Contents/Info.plist"
    /usr/libexec/PlistBuddy -c 'Add :NixUseLocalPersistence bool true' \
      "$app/Contents/PlugIns/OnlyWidgetExtension.appex/Contents/Info.plist"
    ln -s "$app/Contents/MacOS/OnlySwitch" "$out/bin/onlyswitch"

    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck

    app="$out/Applications/OnlySwitch.app"
    test -x "$app/Contents/MacOS/OnlySwitch"
    test -x "$app/Contents/MacOS/OnlySwitchPrivilegedHelper"
    test -d "$app/Contents/PlugIns/OnlyWidgetExtension.appex"
    test ! -e "$app/Contents/Frameworks/Sparkle.framework"
    ! /usr/bin/otool -L "$app/Contents/MacOS/OnlySwitch" | grep -q Sparkle
    ! /usr/libexec/PlistBuddy -c 'Print :SUEnableAutomaticChecks' "$app/Contents/Info.plist" >/dev/null 2>&1
    ! /usr/libexec/PlistBuddy -c 'Print :SUFeedURL' "$app/Contents/Info.plist" >/dev/null 2>&1
    ! /usr/libexec/PlistBuddy -c 'Print :SUPublicEDKey' "$app/Contents/Info.plist" >/dev/null 2>&1
    ! /usr/bin/strings "$app/Contents/MacOS/OnlySwitch" | grep -qE 'appcast\.xml|Check For Update\.\.\.|Check Updates on Launch'
    test -f "$app/Contents/Library/LaunchDaemons/com.jacklandrin.OnlySwitch.PrivilegedHelper.plist"
    /usr/bin/plutil -lint "$app/Contents/Info.plist"

    runHook postInstallCheck
  '';

  meta = {
    description = "Menu bar utility with macOS switches and widgets";
    homepage = "https://github.com/jacklandrin/OnlySwitch";
    downloadPage = "https://github.com/jacklandrin/OnlySwitch/releases";
    changelog = "https://github.com/jacklandrin/OnlySwitch/releases/tag/release_${finalAttrs.version}";
    license = lib.licenses.mit;
    platforms = lib.platforms.darwin;
    sourceProvenance = with lib.sourceTypes; [ fromSource ];
    mainProgram = "onlyswitch";
    # Building needs the host Xcode, which no Nix builder provides.
    hydraPlatforms = [ ];
  };
})
