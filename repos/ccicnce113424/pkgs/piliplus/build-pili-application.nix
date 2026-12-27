# Build logic shared by PiliPlus and its forks. `pilinara` reuses this helper by
# passing its own sources, patches, desktop strings and meta as derivation
# arguments, so the Flutter/patch pipeline lives in exactly one place.
{
  lib,
  flutter350,
  gitMinimal,
  powershell,
  makeDesktopItem,
  copyDesktopItems,
  autoPatchelfHook,
  buildPackages,
  pkg-config,
  alsa-lib,
  mpv-unwrapped,
  libplacebo,
  libappindicator,
  webkitgtk_4_1,
  gtk3,
  libx11,
  libxi,
}:
let
  flutter = flutter350;
in
lib.extendMkDerivation {
  constructDrv = flutter.buildFlutterApplication;

  # Read by `extendDrvArgs`; they describe the fork rather than the derivation.
  excludeDrvArgNames = [
    "srcInfo"
    "desktopName"
    "startupWMClass"
    "commentZhCN"
    "commentZhTW"
  ];

  extendDrvArgs =
    finalAttrs:
    args@{
      srcInfo,
      meta,
      desktopName,
      startupWMClass,
      commentZhCN,
      commentZhTW,
      ...
    }:
    {
      nativeBuildInputs = (args.nativeBuildInputs or [ ]) ++ [
        gitMinimal # used extensively in lib/scripts/patch.ps1
        powershell
        copyDesktopItems
        pkg-config
        autoPatchelfHook
      ];

      buildInputs = (args.buildInputs or [ ]) ++ [
        alsa-lib
        mpv-unwrapped
        libplacebo
        libappindicator
        webkitgtk_4_1
        gtk3
        libx11
        libxi
      ];

      preBuild = (args.preBuild or "") + ''
        # Dart's native build hooks filter PKG_CONFIG_PATH out of the environment.
        mkdir -p .pkg-config
        makeWrapper ${lib.getExe buildPackages.pkg-config} "$PWD/.pkg-config/pkg-config" \
          --prefix PKG_CONFIG_PATH : "$PKG_CONFIG_PATH"
        export PATH="$PWD/.pkg-config:$PATH"

        # see lib/scripts/build.ps1
        cat <<JSON > pili_release.json
        {
          "pili.hash": "${srcInfo.rev}",
          "pili.name": "${finalAttrs.version}",
          "pili.code": ${toString srcInfo.revCount},
          "pili.time": ${toString srcInfo.time}
        }
        JSON

        export FLUTTER_ROOT="$PWD/.flutter-sdk"
        cp -aL '${flutter.sdk}' "$FLUTTER_ROOT"
        chmod -R u+w "$FLUTTER_ROOT"
        git -C "$FLUTTER_ROOT" reset --hard HEAD

        export PUB_CACHE="$PWD/.pub-cache"
        mkdir -p "$PUB_CACHE/hosted/pub.dev"

        # build a writable pub cache with the packages that patch.ps1 patches
        buildWritablePubCache() {
          packageDir="$(jq --arg packageName "$1" -r '
            .packages[]
            | select(.name == $packageName)
            | .rootUri
            | ltrimstr("file://")
            | rtrimstr("/.")
          ' .dart_tool/package_config.json)"
          cacheDir="$PUB_CACHE/hosted/pub.dev/$(basename "$packageDir" | sed 's/^[^-]*-pub-//')"
          cp -a "$packageDir" "$cacheDir"
          chmod -R u+w "$cacheDir"
          echo "$cacheDir"
        }
        materialUiCacheDir="$(buildWritablePubCache material_ui)"
        cupertinoUiCacheDir="$(buildWritablePubCache cupertino_ui)"

        # Keep our writable pub cache entries intact and avoid running pub get offline.
        substituteInPlace lib/scripts/patch.ps1 \
          --replace-fail 'Remove-Item -Path $MaterialUiDir.FullName -Recurse -Force' "" \
          --replace-quiet 'Remove-Item -Path $CupertinoUiDir.FullName -Recurse -Force' "" \
          --replace-fail 'flutter pub get' ""

        HOME="$PWD" GITHUB_WORKSPACE="$PWD" pwsh lib/scripts/patch.ps1 Linux

        # point package resolution at the patched Flutter SDK, material_ui, and cupertino_ui.
        jq \
          --arg flutterRoot "file://$FLUTTER_ROOT" \
          --arg materialRoot "file://$materialUiCacheDir/." \
          --arg cupertinoRoot "file://$cupertinoUiCacheDir/." '
          .packages |= map(
            if (.rootUri | contains("flutter-sdk-")) then
              if .name == "sky_engine" then .rootUri = "\($flutterRoot)/bin/cache/pkg/sky_engine/."
              else .rootUri = "\($flutterRoot)/packages/\(.name)/."
              end
            elif .name == "material_ui" then .rootUri = $materialRoot
            elif .name == "cupertino_ui" then .rootUri = $cupertinoRoot
            else .
            end
          )
        ' .dart_tool/package_config.json > .dart_tool/package_config.json.tmp
        mv .dart_tool/package_config.json.tmp .dart_tool/package_config.json
      '';

      flutterBuildFlags = [
        "--dart-define-from-file=pili_release.json"
      ]
      ++ (args.flutterBuildFlags or [ ]);

      # cnativeapi's @Native bindings dlopen libcnativeapi.so by bare name from the
      # bundled Dart code, i.e. from libapp.so / libflutter_linux_gtk.so rather than
      # the executable, so the bundle's lib/ directory has to be appended to the
      # RUNPATH of the bundle's ELFs.
      appendRunpaths = [ "${placeholder "out"}/app/${finalAttrs.pname}/lib" ];

      postInstall = (args.postInstall or "") + ''
        declare -A sizes=(
          [mdpi]=128
          [hdpi]=192
          [xhdpi]=256
          [xxhdpi]=384
          [xxxhdpi]=512
        )
        for var in "''${!sizes[@]}"; do
          width=''${sizes[$var]}
          install -Dm644 "android/app/src/main/res/drawable-$var/splash.png" \
            "$out/share/icons/hicolor/''${width}x$width/apps/${finalAttrs.pname}.png"
        done
      '';

      desktopItems = (args.desktopItems or [ ]) ++ [
        (makeDesktopItem {
          name = finalAttrs.pname;
          inherit desktopName startupWMClass;
          comment = meta.description;
          extraConfig = {
            "Comment[zh_CN]" = commentZhCN;
            "Comment[zh_TW]" = commentZhTW;
          };
          exec = finalAttrs.pname;
          icon = finalAttrs.pname;
          terminal = false;
          categories = [
            "Video"
            "AudioVideo"
            "Player"
          ];
        })
      ];

      meta = meta // {
        changelog = "${meta.homepage}/releases/tag/${finalAttrs.version}";
        license = lib.licenses.gpl3Plus;
        platforms = lib.platforms.linux;
        mainProgram = finalAttrs.pname;
      };
    };
}
