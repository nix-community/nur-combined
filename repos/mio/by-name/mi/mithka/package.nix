{
  lib,
  callPackage,
  fetchFromGitHub,
  fetchurl,
  flutter,
  nix,
  nix-prefetch-git,
  runCommand,
  yq-go,
  cacert,
  cocoapods,
  coreutils,
  diffutils,
  python3,
  sqlite,
  stdenv,
  writableTmpDirAsHomeHook,
  writeShellApplication,
  writeScript,
  _experimental-update-script-combinators,
  gitUpdater,
  dart,
  git,
  jq,
  pkg-config,
  cmake,
  ninja,
  clang,
  unzip,
  patchelf,
  gtk3,
  glib,
  libsecret,
  keybinder3,
  curl,
  xz,
  libpulseaudio,
  gobject-introspection,
  librsvg,
  libepoxy,
  alsa-lib,
  lz4,
  libglvnd,
  libx11,
  libgbm,
  libdrm,
  mesa,
  jdk,
  wrapGAppsHook3,
}:

let
  # The shared builder adds macOS support around nixpkgs' Flutter build
  # machinery, which otherwise only implements Linux and web targets.
  buildFlutterApp = callPackage ../../nr/nrs-client/build-support/build-flutter-application.nix { };

  isDarwin = stdenv.hostPlatform.isDarwin;

  tdjsonAssetName =
    if isDarwin then
      "tdjson-macos-universal.zip"
    else if stdenv.hostPlatform.isAarch64 then
      "tdjson-linux-arm64.zip"
    else
      "tdjson-linux-x64.zip";

  mdkArchiveName =
    if stdenv.hostPlatform.isAarch64 then "mdk-sdk-linux.tar.xz" else "mdk-sdk-linux-x64.tar.xz";

  mdkSha256 =
    if stdenv.hostPlatform.isAarch64 then
      "d89195411c42d213013f3e48f2ae707dffc6b750a73a56bdf7793dade582d6ae"
    else
      "0e0aee20b1c12cbc2e5b362ad028e556748a39ba9785a1065bed0dea1148a882";

  mdkArchive = fetchurl {
    url = "https://github.com/iebb/f-videoplayer/releases/download/mdk-nightly-2026-08-14/${mdkArchiveName}";
    hash = builtins.convertHash {
      hash = "sha256:${mdkSha256}";
      toHashFormat = "sri";
    };
  };

  updateMithka = writeShellApplication {
    name = "update-mithka";
    runtimeInputs = [
      coreutils
      diffutils
      nix
      nix-prefetch-git
      python3
    ];
    text = ''
      set -euo pipefail

      package_dir=by-name/mi/mithka
      system="$(nix eval --raw --impure --expr builtins.currentSystem)"
      generated="$(nix build --no-link --print-out-paths ".#legacyPackages.''${system}.mithka.pubspecSource")"

      if ! cmp -s "$generated" "$package_dir/pubspec.lock.json"; then
        cp "$generated" "$package_dir/pubspec.lock.json.tmp"
        mv "$package_dir/pubspec.lock.json.tmp" "$package_dir/pubspec.lock.json"
      fi

      python3 ${dart.fetchGitHashesScript} \
        --input "$package_dir/pubspec.lock.json" \
        --output "$package_dir/git-hashes.json"
    '';
  };

  # nixpkgs only ships prebuilt sqlcipher binaries for Linux. Mithka uses the
  # default SQLite implementation, so point both sqlite3.dart backends at the
  # Nixpkgs libraries instead of making a Darwin build depend on sqlcipher.
  sqlite3SourceBuilder =
    { version, src, ... }:
    stdenv.mkDerivation {
      pname = "sqlite3";
      inherit version src;
      inherit (src) passthru;

      setupHook = writeScript "sqlite3-setup-hook" ''
        sqliteFixupHook() {
          runtimeDependencies+=('${lib.getLib sqlite}')
        }

        preFixupHooks+=(sqliteFixupHook)
      '';

      postPatch = ''
        substituteInPlace lib/src/hook/compile/description.dart \
          --replace-fail "return fromGitHub(LibraryType.sqlite3);" "return LookupSystem('sqlite3');"

        substituteInPlace lib/src/hook/compile/description.dart \
          --replace-fail "return fromGitHub(LibraryType.sqlcipher);" "return LookupSystem('sqlcipher');"
      '';

      installPhase = ''
        runHook preInstall
        cp -R . "$out"
        runHook postInstall
      '';
    };

  # fvp comes from a path inside the pinned cineplay monorepo. nixpkgs'
  # prebuilt fvp builder assumes a standalone package on Linux, so select the
  # package subdirectory here and leave Darwin's SDK refresh to upstream.
  fvpSourceBuilder =
    { version, src, ... }:
    let
      packageRoot = src.passthru.packageRoot or ".";
    in
    stdenv.mkDerivation {
      pname = "fvp";
      inherit version;
      src = "${src}/${packageRoot}";

      nativeBuildInputs = [ xz ];

      passthru = (src.passthru or { }) // {
        packageRoot = ".";
      };

      installPhase = ''
        runHook preInstall
        cp -R . "$out"

        # fvp's CMake downloads this SDK at build time. Bake the verified
        # archive's contents and its expected digest into the source so the
        # sandboxed build takes the no-download path. The macro resolves
        # MDK_SDK_ROOT from linux/CMakeLists.txt, hence linux/ here.
        mkdir -p "$out/linux"
        tar -xf ${mdkArchive} -C "$out/linux"
        echo ${mdkSha256} > "$out/linux/mdk-sdk/.fvp-archive-sha256"
        cp ${mdkArchive} "$out/linux/${mdkArchiveName}"
        runHook postInstall
      '';
    };
in
lib.overrideDerivation
  (buildFlutterApp (
    finalAttrs:
    let
      tdjsonManifest = lib.importJSON (finalAttrs.src + "/scripts/tdjson-manifest.json");
      tdjsonAsset = tdjsonManifest.assets.${tdjsonAssetName};
      linuxLibs = [
        gtk3
        glib
        libsecret
        keybinder3
        curl
        xz
        libpulseaudio
        librsvg
        libepoxy
        alsa-lib
        lz4
        libglvnd
        libx11
        libgbm
        libdrm
        mesa
      ];

      tdjson = fetchurl {
        url = "https://github.com/iebb/mithka-tdjson/releases/download/${tdjsonManifest.release_tag}/${tdjsonAssetName}";
        hash = builtins.convertHash {
          hash = "sha256:${tdjsonAsset.sha256}";
          toHashFormat = "sri";
        };
      };
      libtdjson = runCommand "mithka-libtdjson" { nativeBuildInputs = [ unzip ]; } ''
        mkdir -p $out
        unzip -o -j ${tdjson} libtdjson.so -d $out
        chmod +x $out/libtdjson.so
      '';
    in
    {
      pname = "mithka";
      version = "1.14.4";

      src = fetchFromGitHub {
        owner = "iebb";
        repo = "mithka";
        tag = "v${finalAttrs.version}";
        hash = "sha256-0zOBR4Hx7k1EkOuGkxsmHI4WJeIGZcbD/3Xs7pQNrpg=";
      };

      pubspecLock =
        let
          lock = lib.importJSON ./pubspec.lock.json;
        in
        lock
        // {
          packages = {
            # Flutter 3.50's SDK depends on listen, while upstream's Dart
            # 3.12-era lockfile predates that dependency.
            listen = {
              dependency = "transitive";
              description = {
                name = "listen";
                sha256 = "sha256-R1AaCAFqQ/yteSUkOdcj9Q8U+I+nv9ihd+CkF+XJ4fI=";
                url = "https://pub.dev";
              };
              source = "hosted";
              version = "1.0.1";
            };
          }
          // lock.packages;
        };
      gitHashes = lib.importJSON ./git-hashes.json;
      customSourceBuilders.sqlite3 = sqlite3SourceBuilder;
      customSourceBuilders.fvp = fvpSourceBuilder;
      sdkSourceBuilders.flutter =
        name:
        runCommand "flutter-sdk-${name}"
          {
            passthru.packageRoot = ".";
          }
          ''
            for path in '${flutter}/packages/${name}' '${flutter}/bin/cache/pkg/${name}'; do
              if [ -d "$path" ]; then
              cp -RL "$path" "$out"
                chmod -R u+w "$out"
                exit 0
              fi
            done

            echo "The Flutter SDK does not contain the requested package: ${name}" >&2
            exit 1
          '';
      targetFlutterPlatform = if isDarwin then "macos" else "linux";

      dontUseCmakeConfigure = true;

      nativeBuildInputs = [
        cacert
        python3
        git
        jq
        pkg-config
        cmake
        ninja
        clang
      ]
      ++ lib.optionals isDarwin [
        cocoapods
        writableTmpDirAsHomeHook
      ]
      ++ lib.optionals stdenv.hostPlatform.isLinux [
        unzip
        patchelf
        jdk
        wrapGAppsHook3
        gobject-introspection
      ];

      buildInputs = lib.optionals stdenv.hostPlatform.isLinux linuxLibs;

      runtimeDependencies = lib.optionals stdenv.hostPlatform.isLinux linuxLibs;

      postPatch = ''
        chmod -R u+w macos
        cp lib/config/secrets_example.dart lib/config/secrets.dart
      ''
      + lib.optionalString isDarwin ''
        # Upstream's Xcode phase verifies and embeds this file. Pre-seeding the
        # manifest-pinned bytes keeps that phase from downloading during builds.
        install -Dm755 ${tdjson} native-libs/libtdjson.dylib
      ''
      + lib.optionalString stdenv.hostPlatform.isLinux ''
        mkdir -p native-libs
        cp ${libtdjson}/libtdjson.so native-libs/libtdjson.so
        chmod +x native-libs/libtdjson.so

      '';

      preBuild = ''
        export SSL_CERT_FILE="${cacert}/etc/ssl/certs/ca-bundle.crt"
        export GIT_SSL_CAINFO="$SSL_CERT_FILE"
        unset LD

        # The git dependency is immutable in the Nix store, but upstream's MDK
        # freshness policy writes a newly verified SDK into its package. Repoint
        # package_config at a writable copy for that refresh and the build.
        fvp_root="$(
          jq --raw-output '
            .packages[]
            | select(.name == "fvp")
            | .rootUri
            | sub("file://"; "")
            | sub("/$"; "")
          ' .dart_tool/package_config.json
        )"
        cp -R "$fvp_root" fvp
        chmod -R u+w fvp
        jq --arg root "file://$PWD/fvp/." '
          .packages |= map(if .name == "fvp" then .rootUri = $root else . end)
        ' .dart_tool/package_config.json > .dart_tool/package_config.json.tmp
        mv .dart_tool/package_config.json.tmp .dart_tool/package_config.json
      ''
      + lib.optionalString isDarwin ''
        source ${../../../shared/darwin-xcode-shim.sh}
        fakeXcodeSetup

        flutter config --enable-swift-package-manager >/dev/null

        MDK_FVP_ROOT="$PWD/fvp" sh scripts/refresh-apple-mdk.sh refresh
      ''
      + lib.optionalString stdenv.hostPlatform.isLinux ''
        export CC=clang
        export CXX=clang++

        # package:jni's CMake looks for the JNI headers and libjvm.
        export JAVA_HOME="${jdk.home}"

        # Keep Flutter's own pub resolution on the writable fvp copy (which
        # already carries the pinned MDK SDK) when `flutter build` re-runs
        # pub get.
        cat > pubspec_overrides.yaml <<EOF
        dependency_overrides:
          fvp:
            path: ./fvp
        EOF

        # fvp's CMake fetches this archive from the network. Park the pinned
        # copy where deps.cmake looks (linux/, the macro's caller) so the
        # sandboxed build reuses it.
        cp ${mdkArchive} "fvp/linux/${mdkArchiveName}"
      '';

      postInstall = lib.optionalString stdenv.hostPlatform.isLinux ''
        install -m 0755 native-libs/libtdjson.so \
          "$out/app/${finalAttrs.pname}/lib/libtdjson.so"
      '';

      # Flutter has already signed the app. Nix's fixup would strip Mach-O files
      # and invalidate those signatures.
      dontFixup = isDarwin;

      passthru = {
        pubspecSource =
          runCommand "mithka-pubspec.lock.json"
            {
              inherit (finalAttrs) src;
              nativeBuildInputs = [ yq-go ];
            }
            ''
              yq eval --output-format=json --prettyPrint "$src/pubspec.lock" > "$out"
            '';

        updateScript = _experimental-update-script-combinators.sequence [
          (
            (gitUpdater {
              ignoredVersions = ".*nightly.*";
              rev-prefix = "v";
            })
            // {
              supportedFeatures = [ ];
            }
          )
          {
            command = [ "${lib.getExe updateMithka}" ];
            supportedFeatures = [ ];
          }
        ];
      };

      meta = {
        description = "Independent Telegram desktop client built with Flutter and TDLib";
        homepage = "https://github.com/iebb/mithka";
        changelog = "https://github.com/iebb/mithka/releases/tag/v${finalAttrs.version}";
        license = lib.licenses.bsd3;
        sourceProvenance = [
          lib.sourceTypes.fromSource
          lib.sourceTypes.binaryNativeCode
        ];
        platforms = lib.platforms.darwin ++ lib.platforms.linux;
        mainProgram = "Mithka";
      };
    }
    // lib.optionalAttrs isDarwin {
      buildPhase = ''
        runHook preBuild

        flutter build macos --release \
          --dart-define=I_DONT_FUCKING_CARE_ABOUT_TOS=false

        runHook postBuild
      '';

      installPhase = ''
        runHook preInstall

        mkdir -p $out/Applications $out/bin
        cp -a build/macos/Build/Products/Release/Mithka.app $out/Applications/
        ln -s $out/Applications/Mithka.app/Contents/MacOS/Mithka $out/bin/Mithka

        runHook postInstall
      '';
    }
  ))
  (
    _:
    lib.optionalAttrs isDarwin { __noChroot = true; }
    // lib.optionalAttrs stdenv.hostPlatform.isLinux {
      # The shared builder forwards the literal gappsWrapperArgs placeholder to
      # makeWrapper; drop it and let the GTK hook do its own wrapping instead.
      extraWrapProgramArgs = [ ];
    }
  )
