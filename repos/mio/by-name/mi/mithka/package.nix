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
}:

let
  # The shared builder adds macOS support around nixpkgs' Flutter build
  # machinery, which otherwise only implements Linux and web targets.
  buildFlutterApp = callPackage ../../nr/nrs-client/build-support/build-flutter-application.nix { };

  tdjsonAssetName = "tdjson-macos-universal.zip";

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

      passthru = (src.passthru or { }) // {
        packageRoot = ".";
      };

      installPhase = ''
        runHook preInstall
        cp -R . "$out"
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
      tdjson = fetchurl {
        url = "https://github.com/iebb/mithka-tdjson/releases/download/${tdjsonManifest.release_tag}/${tdjsonAssetName}";
        hash = builtins.convertHash {
          hash = "sha256:${tdjsonAsset.sha256}";
          toHashFormat = "sri";
        };
      };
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
      targetFlutterPlatform = "macos";

      nativeBuildInputs = [
        cacert
        cocoapods
        python3
        writableTmpDirAsHomeHook
      ];

      postPatch = ''
        chmod -R u+w macos
        cp lib/config/secrets_example.dart lib/config/secrets.dart

        # Upstream's Xcode phase verifies and embeds this file. Pre-seeding the
        # manifest-pinned bytes keeps that phase from downloading during builds.
        install -Dm755 ${tdjson} native-libs/libtdjson.dylib
      '';

      preBuild = ''
        source ${../../../shared/darwin-xcode-shim.sh}
        fakeXcodeSetup

        export SSL_CERT_FILE="${cacert}/etc/ssl/certs/ca-bundle.crt"
        export GIT_SSL_CAINFO="$SSL_CERT_FILE"
        unset LD

        flutter config --enable-swift-package-manager >/dev/null

        # The git dependency is immutable in the Nix store, but upstream's MDK
        # freshness policy writes a newly verified SDK into its package. Repoint
        # package_config at a writable copy for that refresh and the Xcode build.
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

        MDK_FVP_ROOT="$PWD/fvp" sh scripts/refresh-apple-mdk.sh refresh
      '';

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

      # Flutter has already signed the app. Nix's fixup would strip Mach-O files
      # and invalidate those signatures.
      dontFixup = true;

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
  ))
  (old: {
    __noChroot = true;
  })
