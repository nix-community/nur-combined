{
  lib,
  stdenv,
  fetchFromGitHub,
  gradle_9,
  jdk21,
  androidenv,
  android-translation-layer_patched,
  copyDesktopItems,
  makeDesktopItem,
  makeWrapper,
  writeText,
  desktopToDarwinBundle,
  nix-update-script,
  writeShellApplication,
  jq,
  fetchurl,
  unzip,
  nix,
  coreutils,
}:

let
  # AGP 9.2 pulls Build-Tools 36; keep 37 available for compileSdk 37.
  buildToolsVersion = "36.0.0";
  androidComposition = androidenv.composeAndroidPackages {
    cmdLineToolsVersion = "latest";
    platformVersions = [
      "35"
      "37"
    ];
    buildToolsVersions = [
      buildToolsVersion
      "37.0.0"
    ];
    includeNDK = false;
    includeEmulator = false;
    includeSystemImages = false;
    includeSources = false;
  };
  androidSdk = androidComposition.androidsdk;
  androidSdkRoot = "${androidSdk}/libexec/android-sdk";
  aapt2 = "${androidSdkRoot}/build-tools/${buildToolsVersion}/aapt2";
  gradle = gradle_9.override { java = jdk21; };

  # The Android APK only contains ELF .so libraries. Host native sqlite must be
  # the JVM build of the same androidx.sqlite version so JNI_OnLoad matches the
  # app's BundledSQLiteDriver classes.
  sqliteNative = lib.importJSON ./sqlite-native.json;
  sqliteBundledJvm = fetchurl {
    inherit (sqliteNative) url hash;
  };
in
stdenv.mkDerivation (finalAttrs: {
  pname = "newpipe";
  version = "0.29.4";

  src = fetchFromGitHub {
    owner = "TeamNewPipe";
    repo = "NewPipe";
    tag = "v${finalAttrs.version}";
    hash = "sha256-T+TMJX7Okz5/f+aLjh2uY0zb/Wa+SZCix4chqlRQefU=";
  };

  patches = [
    ./0001-android-only-skip-desktop-ios-and-git.patch
  ];

  postPatch = ''
    # Configuration cache is flaky under the Gradle MITM proxy.
    sed -i 's/org.gradle.configuration-cache=true/org.gradle.configuration-cache=false/' gradle.properties

    printf '%s\n' \
      'sdk.dir=${androidSdkRoot}' \
      'android.aapt2FromMavenOverride=${aapt2}' \
      > local.properties

    echo "android.aapt2FromMavenOverride=${aapt2}" >> gradle.properties

    # assembleRelease depends on lintVital* while checkReleaseBuilds is true.
    # Those tasks resolve lint-gradle and are what records it in the MITM lockfile.
    # Deps generation rebuilds this patched tree and runs the same Gradle task.
    sed -i '/abortOnError = false/a\        checkReleaseBuilds = false' app/build.gradle.kts
    cat ${./disable-lint.gradle.kts} >> build.gradle.kts
  '';

  nativeBuildInputs = [
    copyDesktopItems
    gradle
    jdk21
    makeWrapper
  ]
  ++ lib.optionals stdenv.hostPlatform.isDarwin [
    desktopToDarwinBundle
    unzip
  ];

  mitmCache = gradle.fetchDeps {
    inherit (finalAttrs) pname;
    pkg = finalAttrs.finalPackage;
    # Single lockfile for all platforms: aapt2 comes from androidenv (not Maven) and lint is
    # disabled, so Linux and Darwin resolve the same artifacts.
    data = ./deps.json;
    silent = false;
    useBwrap = false;
  };

  env = {
    JAVA_HOME = jdk21;
    ANDROID_HOME = androidSdkRoot;
    ANDROID_SDK_ROOT = androidSdkRoot;
  };

  env = {
    _JAVA_OPTIONS = "-Djava.net.preferIPv4Stack=true";
  };

  gradleFlags = [
    "-Dorg.gradle.java.home=${jdk21}"
    "-Dfile.encoding=utf-8"
    "-Dorg.gradle.project.android.aapt2FromMavenOverride=${aapt2}"
    # Global lint task. Vital tasks are not registered once checkReleaseBuilds is false.
    "-x"
    "lint"
  ];

  gradleBuildTask = ":app:assembleRelease";
  gradleUpdateTask = finalAttrs.gradleBuildTask;

  # Empty init script: reproducible archives break some Android Gradle Plugin tasks.
  gradleInitScript = writeText "empty-init-script.gradle" "";

  doCheck = false;

  # Gradle MITM + Android SDK license checks need loopback.
  __darwinAllowLocalNetworking = true;

  preBuild = ''
    export HOME="$TMPDIR"
    export _JAVA_OPTIONS="-Djava.net.preferIPv4Stack=true -Duser.home=$TMPDIR"
    export ANDROID_USER_HOME="$TMPDIR/android"
    export GRADLE_USER_HOME="$TMPDIR/gradle"
    mkdir -p "$ANDROID_USER_HOME" "$GRADLE_USER_HOME"
  '';

  installPhase = ''
    runHook preInstall

    install -Dm644 app/build/outputs/apk/release/*.apk \
      "$out/share/newpipe/NewPipe.apk"

    install -Dm644 ${./icon.png} \
      "$out/share/icons/hicolor/192x192/apps/newpipe.png"

    ${lib.optionalString (stdenv.hostPlatform.isDarwin && stdenv.hostPlatform.isAarch64) ''
      mkdir -p "$out/lib/newpipe-native"
      unzip -j ${sqliteBundledJvm} natives/osx_arm64/libsqliteJni.dylib -d "$out/lib/newpipe-native"
    ''}

    makeWrapper ${lib.getExe android-translation-layer_patched} "$out/bin/newpipe" \
      --set-default ATL_UGLY_ENABLE_WEBVIEW "" \
      --set ATL_EXTRA_NATIVE_LIBRARY_DIRS "$out/lib/newpipe-native" \
      --add-flags "--gapplication-app-id=org.schabi.newpipe" \
      --add-flags "$out/share/newpipe/NewPipe.apk"

    runHook postInstall
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "newpipe";
      desktopName = "NewPipe";
      comment = "Libre lightweight streaming frontend";
      exec = "newpipe";
      icon = "newpipe";
      categories = [
        "AudioVideo"
        "Video"
        "Player"
        "TV"
      ];
      startupWMClass = "org.schabi.newpipe";
    })
  ];

  passthru.updateScript = writeShellApplication {
    name = "update-newpipe";
    runtimeInputs = [
      jq
      nix
      coreutils
    ];
    text = ''
      export UPDATE_NIX_ATTR_PATH="newpipe"
      ${lib.escapeShellArgs (nix-update-script { })} "$@"
      depsFile="by-name/ne/newpipe/deps.json"
      if [ -f "$depsFile" ]; then
        jq 'del(."https:/"?."api.github")' "$depsFile" > "$depsFile.tmp" && mv "$depsFile.tmp" "$depsFile"

        sqliteNativeFile="by-name/ne/newpipe/sqlite-native.json"
        sqliteVersion="$(
          jq -r '."https:/" | keys[] | select(test("/androidx/sqlite#sqlite-bundled-android/")) | sub(".*/"; "")' "$depsFile" \
            | sort -V | tail -n 1
        )"
        if [ -n "$sqliteVersion" ]; then
          sqliteJarUrl="https://dl.google.com/dl/android/maven2/androidx/sqlite/sqlite-bundled-jvm/$sqliteVersion/sqlite-bundled-jvm-$sqliteVersion.jar"
          if [ "$(jq -r '.url' "$sqliteNativeFile")" != "$sqliteJarUrl" ]; then
            sqliteNix32="$(${nix}/bin/nix-prefetch-url "$sqliteJarUrl" 2>/dev/null | tail -n 1)"
            sqliteHash="$(${nix}/bin/nix hash convert --hash-algo sha256 --to sri "$sqliteNix32")"
            jq -n --arg url "$sqliteJarUrl" --arg hash "$sqliteHash" \
              '{ url: $url, hash: $hash }' > "$sqliteNativeFile.tmp"
            mv "$sqliteNativeFile.tmp" "$sqliteNativeFile"
          fi
        fi
      fi
    '';
  };

  meta = {
    description = "NewPipe Android app built from source, launched via patched Android Translation Layer";
    homepage = "https://newpipe.net";
    changelog = "https://github.com/TeamNewPipe/NewPipe/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.gpl3Plus;
    maintainers = with lib.maintainers; [ ];
    mainProgram = "newpipe";
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
    sourceProvenance = with lib.sourceTypes; [
      fromSource
      binaryBytecode # gradle mitm cache
    ];
  };
})
