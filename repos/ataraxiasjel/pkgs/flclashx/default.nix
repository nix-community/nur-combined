{
  lib,
  stdenv,
  fetchurl,
  fetchFromGitHub,
  unzip,
  buildGoModule,
  rustPlatform,
  flutter,
  imagemagick,
  yq-go,
  diffutils,
  copyDesktopItems,
  makeDesktopItem,
  autoPatchelfHook,
  gtk3,
  glib,
  libayatana-appindicator,
  libx11,
  nix-update-script,
  _experimental-update-script-combinators,
}:

let
  pname = "flclashx";

  # Keep these in step with build_config.yaml and pubspec.yaml; postPatch
  # fails if they drift.
  coreVersion = "v1.19.36";
  coreName = "FlClashCore";
  helperName = "FlClashXHelperService";
  goTags = [ "with_gvisor" ];
  goLdflags = [
    "-w"
    "-s"
  ];
  rootSdkConstraint = ">=3.10.0 <4.0.0";
  gitHashes = {
    launch_at_startup = "sha256-vr679QsLuIYyW9gaAHA4Uya4f6spWHViijDJSEnfrPw=";
  };

  sqliteVersion = "3530400";
  sqliteYear = "2026";
  sqliteHash = "sha256-HnHd+ThJxqbs9YuCfAaSBz0t1+5AGWFYBo97KfQi6H0=";
  sqliteDir = "sqlite-amalgamation-${sqliteVersion}";

  # pubspec.yaml declares `rust_api` and `setup` hooks that need cargo, Go and
  # network access unavailable in the sandbox, so both are built here and the
  # hooks are switched off.
  #
  # `sqlite3`'s hook defaults to downloading a prebuilt binary from GitHub,
  # which cannot work in the sandbox either. Point it at a source amalgamation.
  sqliteAmalgamation = stdenv.mkDerivation {
    pname = "sqlite-amalgamation";
    version = sqliteVersion;

    src = fetchurl {
      url = "https://sqlite.org/${sqliteYear}/${sqliteDir}.zip";
      hash = sqliteHash;
    };

    nativeBuildInputs = [ unzip ];

    dontConfigure = true;
    dontBuild = true;

    # unpackPhase has already moved us into the amalgamation directory.
    installPhase = ''
      runHook preInstall
      mkdir -p $out/${sqliteDir}
      cp -r . $out/${sqliteDir}/
      runHook postInstall
    '';
  };
in
flutter.buildFlutterApplication (
  finalAttrs:
  let
    core = buildGoModule {
      pname = "${pname}-core";
      version = finalAttrs.version;
      src = "${finalAttrs.src}/core";

      vendorHash = "sha256-aJ2ZieUiTXKRTBknFyxn6dqeXWRUuE4tiND6Lg36Wcw=";

      subPackages = [ "cmd/core" ];

      env.CGO_ENABLED = 0;

      # mihomo copies constant.Version into package-level vars during init, so
      # only the linker reaches every reader.
      ldflags = goLdflags ++ [
        "-X"
        "github.com/metacubex/mihomo/constant.Version=${coreVersion}"
      ];

      tags = goTags;

      postInstall = ''
        mv $out/bin/core $out/bin/${coreName}
      '';

      meta = {
        description = "The FlClash Core, FlClashX's mihomo build";
        mainProgram = coreName;
      };
    };

    # Replaces libclash/linux/FlClashXHelperService and manifest.json, which the
    # `setup` hook builds together. build.rs bakes the Core's hash in through
    # CORE_SHA256, and the app and the Helper both re-check that hash against
    # manifest.json before a Core may run. Reading it off the finished Core here
    # keeps the binary and the manifest from drifting.
    helper = rustPlatform.buildRustPackage {
      pname = "${pname}-helper";
      version = finalAttrs.version;
      src = "${finalAttrs.src}/services/helper";

      cargoHash = "sha256-M7m+rs96S4CkQK/mnJ+5IcHXQKMl3Yp2bovdpwc+Nn4=";

      env.CORE_NAME = coreName;

      preBuild = ''
        export CORE_SHA256=$(sha256sum ${core}/bin/${coreName} | cut -d' ' -f1)
      '';

      postInstall = ''
        mv $out/bin/helper $out/bin/${helperName}
        printf '{"coreSha256":"%s"}\n' "$CORE_SHA256" > $out/manifest.json
      '';

      # The Helper's tests spawn processes and assume an installed unit.
      doCheck = false;

      meta = {
        description = "The FlClashX Helper, which starts the Core with the privileges TUN mode needs";
        mainProgram = helperName;
      };
    };

    # Replaces lib/librust_api.so, which the `rust_api` hook builds and registers
    # as a native asset.
    rustApi = rustPlatform.buildRustPackage {
      pname = "${pname}-rust-api";
      version = finalAttrs.version;
      src = "${finalAttrs.src}/plugins/rust_api";

      cargoRoot = "rust";
      buildAndTestSubdir = "rust";

      cargoHash = "sha256-5ie8iNeumnThUHet6BULxlqEygVfbE+YoZ9SQxk9Lrc=";

      doCheck = false;

      meta.description = "The FlClashX flutter_rust_bridge library";
    };
  in
  {
    inherit pname;
    version = "0.5.13";

    src = fetchFromGitHub {
      owner = "flclashx";
      repo = "FlClashX";
      tag = "v${finalAttrs.version}";
      hash = "sha256-yKZNtHnLPRetICVk3L71xSxJRbRKP3+ap3z/7zvWDh0=";
    };

    # buildDartApplication reads the root package's Dart language version from
    # `sdks.dart` in this lock file (>=3.13.2, so 3.13), but pub reads it from
    # pubspec.yaml's `environment.sdk` (>=3.10.0, so 3.10). The difference is not
    # cosmetic: 3.13 turned `final` in a parameter list into an error, and
    # lib/views/profiles/custom/{groups,rules}.dart still use it. Override it
    # with the constraint from the literal above so it keeps matching pub.
    pubspecLock = (lib.importJSON ./pubspec.lock.json) // {
      sdks = (lib.importJSON ./pubspec.lock.json).sdks // {
        dart = rootSdkConstraint;
      };
    };

    inherit gitHashes;

    # APP_ENV picks the stable bundle id (com.follow.clashx) rather than a
    # pre-release's, and both versions fill the About pane and the UA.
    flutterBuildFlags = [
      "--dart-define=APP_ENV=stable"
      "--dart-define=APP_VERSION=${finalAttrs.version}"
      "--dart-define=CORE_VERSION=${coreVersion}"
    ];

    # flutter_rust_bridge opens librust_api.so with dlopen from inside
    # libflutter_linux_gtk.so, which resolves through the caller's RUNPATH and
    # LD_LIBRARY_PATH -- not the executable's. Put the bundled lib/ (librust_api.so
    # and libsqlite3.so) on LD_LIBRARY_PATH.
    extraWrapProgramArgs = [
      "--prefix"
      "LD_LIBRARY_PATH"
      ":"
      "${placeholder "out"}/app/${pname}/lib"
    ];

    nativeBuildInputs = [
      copyDesktopItems
      autoPatchelfHook
      yq-go
      imagemagick
      diffutils
    ];

    buildInputs = [
      gtk3
      glib
      libayatana-appindicator
      libx11
    ];

    postPatch = ''
      # Bare `yq` here is Python yq, which buildDartApplication puts on PATH;
      # only mikefarah's understands `-i` with a jq-style expression.
      yqBin=${lib.getExe yq-go}
      $yqBin -i '
        .hooks.user_defines.setup.build_assets = false |
        .hooks.user_defines.rust_api.build_assets = false |
        .hooks.user_defines.sqlite3.source = "source" |
        .hooks.user_defines.sqlite3.path = "${sqliteAmalgamation}/${sqliteDir}/sqlite3.c"
      ' pubspec.yaml
      $yqBin -e '.hooks.user_defines.setup.build_assets == false' pubspec.yaml
      $yqBin -e '.hooks.user_defines.rust_api.build_assets == false' pubspec.yaml
      $yqBin -e '.hooks.user_defines.sqlite3.source == "source"' pubspec.yaml

      $yqBin -e '.environment.sdk == "${rootSdkConstraint}"' pubspec.yaml
      $yqBin -e '.core_version == "${coreVersion}"' build_config.yaml
      $yqBin -e '.core_name == "${coreName}"' build_config.yaml
      $yqBin -e '.helper_name == "${helperName}"' build_config.yaml
      $yqBin -e '.tags == "${lib.concatStringsSep "," goTags}"' build_config.yaml
      $yqBin -e '.go_ldflags == "${lib.concatStringsSep " " goLdflags}"' build_config.yaml

      $yqBin eval --output-format=json --prettyPrint pubspec.lock > .pubspec.lock.json
      if ! diff -u ${./pubspec.lock.json} .pubspec.lock.json; then
        echo "pubspec.lock.json is out of date; regenerate it with update.sh" >&2
        exit 1
      fi
      rm -f .pubspec.lock.json
    '';

    # linux/CMakeLists.txt installs these three from libclash/linux during
    # flutter_assemble, which runs inside buildPhase.
    preBuild = ''
      mkdir -p libclash/linux
      cp ${core}/bin/${coreName} libclash/linux/${coreName}
      cp ${helper}/bin/${helperName} libclash/linux/${helperName}
      cp ${helper}/manifest.json libclash/linux/manifest.json
    '';

    postInstall = ''
      # Beside the executable the app resolves corePath/helperPath from, and in
      # the lib/ dir extraWrapProgramArgs puts on LD_LIBRARY_PATH so dlopen finds it.
      install -Dm755 ${rustApi}/lib/librust_api.so $out/app/${pname}/lib/librust_api.so

      # installPhase symlinks every top-level bundle file into bin/, but
      # dartFixupHook wraps everything it finds there as if it were a Dart
      # executable, which fails on manifest.json and would put a shell script in
      # front of the Core. Nothing launches these by name; the app addresses them
      # relative to its own resolved path.
      rm -f $out/bin/${coreName} $out/bin/${helperName} $out/bin/manifest.json

      mkdir -p $out/share/icons/hicolor/512x512/apps
      magick assets/images/icon.png -resize 512x512 \
        $out/share/icons/hicolor/512x512/apps/${pname}.png
    '';

    # fixupPhase strips the binaries after installPhase, and the Helper refuses to
    # spawn a Core whose SHA256 disagrees with manifest.json. The two only match
    # because the Core arrives already stripped; if a future nixpkgs starts
    # rewriting it, fail the build here instead of shipping an app whose TUN mode
    # silently degrades to the direct-Core path.
    postFixup = ''
      expected=$(sed -n 's/.*"coreSha256":"\([0-9a-f]*\)".*/\1/p' $out/app/${pname}/manifest.json)
      actual=$(sha256sum $out/app/${pname}/${coreName} | cut -d' ' -f1)
      if [ "$expected" != "$actual" ]; then
        echo "manifest.json records $expected, but the bundled Core hashes to $actual" >&2
        exit 1
      fi
    '';

    desktopItems = [
      (makeDesktopItem {
        name = pname;
        exec = "FlClashX %U";
        icon = pname;
        desktopName = "FlClashX";
        genericName = "Proxy client";
        comment = "Proxy client based on ClashMeta, simple and easy to use";
        categories = [ "Network" ];
        keywords = [
          "FlClashX"
          "Clash"
          "ClashMeta"
          "Proxy"
        ];
        startupNotify = true;
        startupWMClass = "com.follow.clashx";
        mimeTypes = [
          "x-scheme-handler/clash"
          "x-scheme-handler/clashmeta"
          "x-scheme-handler/flclash"
          "x-scheme-handler/flclashx"
          "x-scheme-handler/clashx"
        ];
      })
    ];

    passthru = {
      inherit
        core
        helper
        rustApi
        coreVersion
        ;

      updateScript = _experimental-update-script-combinators.sequence [
        (nix-update-script {
          extraArgs = [
            "--subpackage"
            "core"
            "--subpackage"
            "helper"
            "--subpackage"
            "rustApi"
          ];
        })
        [
          ./update.sh
          "./pkgs/flclashx"
        ]
      ];
    };

    meta = {
      description = "Proxy client based on ClashMeta, simple and easy to use";
      homepage = "https://github.com/flclashx/FlClashX";
      changelog = "https://github.com/flclashx/FlClashX/releases/tag/v${finalAttrs.version}";
      license = lib.licenses.gpl3Plus;
      maintainers = with lib.maintainers; [ ataraxiasjel ];
      mainProgram = "FlClashX";
      platforms = [ "x86_64-linux" ];
      # Flutter 3.50.0/3.50.1 deadlock presenting to the Wayland subsurface
      # renderer, fixed in 3.50.2.
      broken = lib.versionOlder flutter.version "3.50.2";
    };
  }
)
