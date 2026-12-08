{
  lib,
  writeShellApplication,
  stdenv,
  python3,
  fetchFromGitHub,
  gradle_9,
  jdk21,
  alsa-lib,
  autoPatchelfHook,
  copyDesktopItems,
  cups,
  file,
  fontconfig,
  freetype,
  glib,
  gtk3,
  imagemagick,
  libicns,
  libGL,
  libx11,
  libxcursor,
  libxext,
  libxi,
  libxinerama,
  libxkbcommon,
  libxrandr,
  libxrender,
  libxtst,
  makeDesktopItem,
  makeWrapper,
  mpv,
  mpv-unwrapped,
  mpvScripts ? null,
  yt-dlp,
  nix-update,
  nix,
  curl,
  git,
  zlib,
}:

let
  jdk = jdk21;
  gradle = gradle_9.override { java = jdk; };

  mpvPkg =
    if (stdenv.hostPlatform.isLinux && mpvScripts != null) then
      (mpv.override { scripts = [ mpvScripts.mpris ]; })
    else if stdenv.hostPlatform.isDarwin then
      # nixpkgs' mpv 0.42 is built with libcurl on darwin and segfaults right
      # after startup, before the IPC socket is created. Dropping libcurl makes
      # it use ffmpeg's HTTP stack for streaming instead.
      mpv.override { mpv-unwrapped = mpv-unwrapped.override { curlSupport = false; }; }
    else
      mpv;

  # Compose Desktop native launcher + Skiko/JNA runtime libs.
  runtimeLibs = lib.optionals stdenv.hostPlatform.isLinux [
    alsa-lib
    cups
    file
    fontconfig
    freetype
    glib
    gtk3
    libGL
    libx11
    libxcursor
    libxext
    libxi
    libxinerama
    libxkbcommon
    libxrandr
    libxrender
    libxtst
    zlib
  ];

  # The :lyrics submodule supplies the JVM-only lyrics providers (lrc.red, kugou,
  # paxsenix, TTML parsers...); it is pure Kotlin/JVM, so the port builds it for real.
  lyricsSrc = fetchFromGitHub {
    owner = "rukamori";
    repo = "lyrics";
    rev = "182e0d3a86bb94c9f5e5b7d90b8f91f7cee1c8ec";
    hash = "sha256-SaDa80YYHG6EO91wDEa0j7cn4eP1DxGDfvry8YjqJEc=";
  };

  # The :core submodule lives in a separate repo; fetch it at the pinned commit.
  coreSrc = fetchFromGitHub {
    owner = "rukamori";
    repo = "core";
    rev = "c331f66f3cfb7b1dfcf77599eb284a9a4974c55a";
    hash = "sha256-j6S1dxEMSY1HRv/5vQUGrL6tDsWoeYH2s54ZXRbvrGE=";
  };

  unwrapped = stdenv.mkDerivation (finalAttrs: {
    pname = "archivetune-unwrapped";
    version = "16.1.0";

    strictDeps = true;

    src = fetchFromGitHub {
      owner = "rukamori";
      repo = "ArchiveTune";
      tag = "v${finalAttrs.version}";
      hash = "sha256-QAt3PkBpDDREKIVmXkAOnwCo9FdiFkIII1sZ+Rrf33A=";
    };

    postPatch = ''
      # Wire the pinned :core and :lyrics submodule sources into place.
      rm -rf core lyrics
      cp -r ${coreSrc} core
      cp -r ${lyricsSrc} lyrics
      chmod -R +w core lyrics

      for p in \
        ${./core-playlist.patch} \
        ${./root-build.patch} \
        ${./app-source.patch} \
        ${./player-loading-position.patch} \
        ${./static-analysis-fixes.patch} \
        ${./history-refresh.patch}; do
        patch -p1 < "$p"
      done

      # Drop Android-only subsystems and apply cross-file desktop rewrites.
      python3 ${./narrow.py}

      install -Dm644 ${./files/app-build.gradle.kts} app/build.gradle.kts
      install -Dm644 ${./files/settings.gradle.kts} settings.gradle.kts
      install -Dm644 ${./files/modules-build.gradle.kts} modules/build.gradle.kts

      # Kotlin files the port replaces or adds wholesale.
      port_file() {
        install -Dm644 "${./files}/$1" "app/src/main/kotlin/moe/rukamori/archivetune/$2"
      }
      port_file AodPlayerScreen.kt ui/player/AodPlayerScreen.kt
      port_file AodShapeUtils.kt ui/utils/AodShapeUtils.kt
      port_file AppUpdateInstaller.kt utils/AppUpdateInstaller.kt
      port_file BitPerfectShim.kt playback/bitperfect/BitPerfectOutput.kt
      port_file CanvasArtworkPlayer.kt ui/player/CanvasArtworkPlayer.kt
      port_file ComposeToImage.kt utils/ComposeToImage.kt
      port_file CompositionLocals.kt CompositionLocals.kt
      port_file CustomFontLoader.kt ui/theme/CustomFontLoader.kt
      port_file DesktopLoginScreen.kt ui/screens/LoginScreen.kt
      port_file DesktopMain.kt DesktopMain.kt
      port_file DiscordPresenceManager.kt ui/screens/settings/DiscordPresenceManager.kt
      port_file DownloadUtil.kt playback/DownloadUtil.kt
      port_file ExoDownloadService.kt playback/ExoDownloadService.kt
      port_file MediaLibrarySessionCallback.kt playback/MediaLibrarySessionCallback.kt
      port_file MusicDatabase.kt db/MusicDatabase.kt
      port_file MusicService.kt playback/MusicService.kt
      port_file MusicServiceWidgetUpdater.kt playback/MusicServiceWidgetUpdater.kt
      port_file SystemTheme.kt utils/SystemTheme.kt
      port_file UpdateNotificationManager.kt utils/UpdateNotificationManager.kt
      port_file Updater.kt utils/Updater.kt
      port_file YoutubeiModels.kt morideobfuscator/youtubei/YoutubeiModels.kt
      port_file YoutubeiResolver.kt morideobfuscator/youtubei/YoutubeiResolver.kt

      # JVM shims for the two Android-only Room helpers that KSP emits.
      install -Dm644 ${./files/RoomJvmSupport.kt} app/src/main/kotlin/androidx/room/util/RoomJvmSupport.kt

      cp -r ${./android-stubs} android-stubs
      chmod -R +w android-stubs

      # Keep BuildConfig.VERSION_NAME in sync with the package version.
      substituteInPlace android-stubs/src/main/kotlin/moe/rukamori/archivetune/BuildConfig.kt \
        --replace-fail 'const val VERSION_NAME = "@VERSION_NAME@"' 'const val VERSION_NAME = "${finalAttrs.version}"'

      # Generate R.kt and Compose string/drawable/plural lookup tables from upstream res/.
      python3 ${./files/gen_string_resources.py}

      # Room KMP uses RoomRawQuery instead of Android's SupportSQLiteQuery/SimpleSQLiteQuery.
      substituteInPlace app/src/main/kotlin/moe/rukamori/archivetune/db/DatabaseDao.kt \
        --replace-fail "import androidx.sqlite.db.SupportSQLiteQuery" "import androidx.room.RoomRawQuery" \
        --replace-fail "supportSQLiteQuery: SupportSQLiteQuery" "supportSQLiteQuery: RoomRawQuery"
      substituteInPlace app/src/main/kotlin/moe/rukamori/archivetune/extensions/StringExt.kt \
        --replace-fail "import androidx.sqlite.db.SimpleSQLiteQuery" "import androidx.room.RoomRawQuery" \
        --replace-fail "fun String.toSQLiteQuery(): SimpleSQLiteQuery = SimpleSQLiteQuery(this)" \
                       "fun String.toSQLiteQuery(): RoomRawQuery = RoomRawQuery(this)"

      # Compose Desktop has no Android R.font loader; type as FontFamily so Theme.kt needs no cast.
      substituteInPlace app/src/main/kotlin/moe/rukamori/archivetune/ui/theme/Type.kt \
        --replace-fail "val AppFontFamily = FontFamily(Font(R.font.poppins))" "val AppFontFamily: FontFamily = FontFamily.Default" \
        --replace-fail "val LyricsFontFamily = FontFamily(Font(R.font.sfprodisplaybold))" "val LyricsFontFamily: FontFamily = FontFamily.Default"

      # Bypass NetworkGatekeeper unofficial build block
      substituteInPlace core/src/main/kotlin/moe/rukamori/archivetune/innertube/NetworkGatekeeper.kt \
        --replace-fail "AtomicBoolean(true)" "AtomicBoolean(false)"

      # Keep the latest local-history write so the history tab can reload after it subscribes.
      substituteInPlace core/src/main/kotlin/moe/rukamori/archivetune/innertube/YouTube.kt \
        --replace-fail "MutableSharedFlow<Unit>(extraBufferCapacity = 1)" "MutableSharedFlow<Unit>(replay = 1, extraBufferCapacity = 1)"

      # Replace Looper.getMainLooper() main thread check in DataStore.kt with AWT EventQueue.isDispatchThread()
      substituteInPlace app/src/main/kotlin/moe/rukamori/archivetune/utils/DataStore.kt \
        --replace-fail "import android.os.Looper" "import java.awt.EventQueue" \
        --replace-fail "Looper.getMainLooper().thread == Thread.currentThread()" "EventQueue.isDispatchThread()"

      # Prevent ExploreScreen from returning early when backStackEntry is null
      substituteInPlace app/src/main/kotlin/moe/rukamori/archivetune/ui/screens/ExploreScreen.kt \
        --replace-fail "val scrollToTop by backStackEntry" "val scrollToTop = backStackEntry" \
        --replace-fail "?.collectAsState() ?: return" "?.collectAsState()?.value ?: false"

      # Pass preloadItem to YouTubeQueue.playlist in HomeScreenComponents.kt
      substituteInPlace app/src/main/kotlin/moe/rukamori/archivetune/ui/screens/HomeScreenComponents.kt \
        --replace-fail "playerConnection.playQueue(YouTubeQueue.playlist(songEndpoint))" \
                       "playerConnection.playQueue(YouTubeQueue.playlist(songEndpoint, song.toMediaMetadata()))"

      # Generate macOS icns icon
      mkdir -p app/build/iconset
      for s in 16 32 48 128 256 512 1024; do
        magick app/src/main/res/mipmap-xxxhdpi/ic_launcher.png -resize ''${s}x''${s} app/build/iconset/icon_''${s}.png
      done
      png2icns app/ArchiveTune.icns app/build/iconset/icon_*.png
      rm -rf app/build/iconset
    '';

    env.JAVA_HOME = jdk;

    gradleFlags = [
      "-Dfile.encoding=utf-8"
      "-Dorg.gradle.native=false"
      "-Djava.net.preferIPv4Stack=true"
      "--no-daemon"
    ];

    gradleBuildTask = ":app:createReleaseDistributable";
    gradleUpdateTask = finalAttrs.gradleBuildTask;

    gradleUpdateScript = ''
      runHook preBuild

      # deps.json is shared by every Nix host, but compose.desktop.currentOs only pulls
      # the desktop binaries of the OS Gradle thinks it runs on. Resolve the whole
      # dependency graph once per supported target (the nixpkgs gradle setup hook
      # supplies nixDownloadDeps under IN_GRADLE_UPDATE_DEPS) so a lock generated on
      # darwin also builds on linux and vice versa.
      gradle :app:nixDownloadDeps -Dos.name=Linux -Dos.arch=amd64
      gradle :app:nixDownloadDeps -Dos.name=Linux -Dos.arch=aarch64
      gradle :app:nixDownloadDeps -Dos.name='Mac OS X' -Dos.arch=amd64
      gradle :app:nixDownloadDeps -Dos.name='Mac OS X' -Dos.arch=aarch64

      gradle ${finalAttrs.gradleBuildTask}

      runHook postGradleUpdate
    '';

    nativeBuildInputs = [
      imagemagick
      libicns
      python3
      gradle
      jdk
    ]
    ++ lib.optionals stdenv.hostPlatform.isLinux [
      autoPatchelfHook
      copyDesktopItems
    ];

    buildInputs = runtimeLibs;

    mitmCache = gradle.fetchDeps {
      inherit (finalAttrs) pname;
      pkg = finalAttrs.finalPackage;
      data = ./deps.json;
      silent = false;
      useBwrap = false;
    };

    __darwinAllowLocalNetworking = true;
    sandboxProfile = lib.optionalString stdenv.hostPlatform.isDarwin ''
      (allow file-read* (literal "/usr/bin/codesign"))
      (allow process-exec (literal "/usr/bin/codesign"))
      (allow process-fork)
    '';

    preBuild = ''
      export HOME=$(mktemp -d)
      export ANDROID_USER_HOME="$HOME/.android"
      mkdir -p "$ANDROID_USER_HOME"
      export JAVA_TOOL_OPTIONS="-Djava.net.preferIPv4Stack=true"
    '';

    doCheck = false;

    installPhase = ''
      runHook preInstall

      if [ -d app/build/compose/binaries/main-release/app/ArchiveTune.app ]; then
        # macOS: the .app bundle jpackage produced.
        mkdir -p $out/Applications
        cp -a app/build/compose/binaries/main-release/app/ArchiveTune.app $out/Applications/
        cp -f app/ArchiveTune.icns $out/Applications/ArchiveTune.app/Contents/Resources/ArchiveTune.icns

        # Replace the bundled JRE with the nixpkgs one.
        rm -rf $out/Applications/ArchiveTune.app/Contents/runtime
        jdk_mac=$(ls -d ${jdk.home}/Library/Java/JavaVirtualMachines/*.jdk)
        ln -s "$jdk_mac" $out/Applications/ArchiveTune.app/Contents/runtime
      else
        # Linux: the jpackage app image.
        mkdir -p $out/lib
        cp -a app/build/compose/binaries/main-release/app/ArchiveTune $out/lib/archivetune

        # Replace the bundled JRE with the nixpkgs one.
        rm -rf $out/lib/archivetune/lib/runtime
        ln -s ${jdk.home} $out/lib/archivetune/lib/runtime

        for s in 16 32 48 64 128 256 512; do
          mkdir -p "$out/share/icons/hicolor/''${s}x''${s}/apps"
          magick app/src/main/res/mipmap-xxxhdpi/ic_launcher.png -resize ''${s}x''${s} \
            "$out/share/icons/hicolor/''${s}x''${s}/apps/archivetune.png"
        done
      fi

      runHook postInstall
    '';

    desktopItems = lib.optionals stdenv.hostPlatform.isLinux [
      (makeDesktopItem {
        name = "archivetune";
        exec = "archivetune";
        icon = "archivetune";
        desktopName = "ArchiveTune";
        genericName = "Music Player";
        comment = "The Cutest Music Player with YouTube Music support";
        categories = [
          "AudioVideo"
          "Audio"
          "Player"
        ];
        startupWMClass = "ArchiveTune";
      })
    ];

    passthru.updateScript = writeShellApplication {
      name = "update-archivetune";
      runtimeInputs = [
        nix-update
        nix
        curl
        python3
        git
      ];
      text = ''
        export UPDATE_NIX_ATTR_PATH="archivetune.unwrapped"
        exec ${python3}/bin/python3 ${./update.py} "$@"
      '';
    };

    meta = {
      description = "Cute music player with local file and YouTube Music support (Desktop via Compose Multiplatform)";
      homepage = "https://github.com/rukamori/ArchiveTune";
      license = lib.licenses.gpl3Plus;
      maintainers = with lib.maintainers; [ mio ];
      platforms = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
      mainProgram = "archivetune";
      sourceProvenance = with lib.sourceTypes; [
        fromSource
        binaryBytecode # gradle mitm cache
      ];
    };
  });
in
stdenv.mkDerivation {
  pname = "archivetune";
  inherit (unwrapped) version meta;

  nativeBuildInputs = [ makeWrapper ];

  dontUnpack = true;
  dontBuild = true;

  sandboxProfile = lib.optionalString stdenv.hostPlatform.isDarwin ''
    (allow file-read* (literal "/usr/bin/codesign"))
    (allow process-exec (literal "/usr/bin/codesign"))
    (allow process-fork)
  '';

  installPhase = ''
    mkdir -p $out
    cp -a ${unwrapped}/* $out/
    chmod -R u+w $out

    # jpackage keeps the launcher inside the app image, so pick the layout this
    # platform produced. Both keep the JVM options in a sibling .cfg.
    if [ -d $out/Applications/ArchiveTune.app ]; then
      app=$out/Applications/ArchiveTune.app/Contents
      launcher=$app/MacOS/ArchiveTune
      cfg=$app/app/ArchiveTune.cfg
    else
      app=$out/lib/archivetune
      launcher=$app/bin/ArchiveTune
      cfg=$app/lib/app/ArchiveTune.cfg
    fi

    if [ -f "$cfg" ]; then
      echo "java-options=-Darchivetune.mpv.path=${mpvPkg}/bin/mpv" >> "$cfg"
    fi
    # jpackage does not pass the bundle icon to the JVM, so set it for the dock.
    if [ -f "$cfg" ] && [ -d $out/Applications/ArchiveTune.app ]; then
      echo "java-options=-Xdock:icon=$app/Resources/ArchiveTune.icns" >> "$cfg"
    fi

    mkdir -p $out/bin
    makeWrapper "$launcher" $out/bin/archivetune \
      --prefix PATH : "${
        lib.makeBinPath [
          mpvPkg
          yt-dlp
        ]
      }" \
      --set ARCHIVETUNE_MPV_PATH "${mpvPkg}/bin/mpv" \
      ${lib.optionalString stdenv.hostPlatform.isLinux "--prefix LD_LIBRARY_PATH : \"${lib.makeLibraryPath runtimeLibs}\""}
  '';

  postFixup = ''
    if [ -d $out/Applications/ArchiveTune.app ] && [ -x /usr/bin/codesign ]; then
      /usr/bin/codesign -f -s - $out/Applications/ArchiveTune.app || true
    fi
  '';

  passthru = (unwrapped.passthru or { }) // {
    inherit unwrapped;
  };
}
