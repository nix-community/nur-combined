{
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
  coreutils,
  pkg-config,
  copyDesktopItems,
  makeDesktopItem,
  wrapGAppsHook3,
  gtk3,
  libayatana-appindicator,
  alsa-lib,
  fontconfig,
  freetype,
  dbus,
  openssl,
  sqlite,
  libx11,
  libxcb,
  libxkbcommon,
  wayland,
  libGL,
  libglvnd,
  gst_all_1,
  telegram-desktop,
  apiId ? null,
  apiHash ? null,
  nix-update,
  writeShellApplication,
  gnused,
  git,
}:

let
  inherit (stdenv.hostPlatform) isDarwin isLinux;

  # Reuse the Telegram API credentials already supplied by nixpkgs's
  # telegram-desktop (reading only plain strings from cmakeFlags, without
  # adding telegram-desktop to the build or runtime closure).
  extractCmakeFeature =
    name:
    let
      values = lib.concatMap (
        flag:
        let
          match = builtins.match "-D${name}(:[A-Z]+)?=(.+)" flag;
        in
        lib.optional (match != null) (builtins.elemAt match 1)
      ) telegram-desktop.unwrapped.cmakeFlags;
    in
    assert lib.assertMsg (
      values != [ ]
    ) "oxigram: could not find ${name} in telegram-desktop.unwrapped.cmakeFlags";
    builtins.head values;

  resolvedApiId =
    assert lib.assertMsg (
      (apiId == null) == (apiHash == null)
    ) "oxigram: apiId and apiHash must either both be set or both be null";
    if apiId != null then toString apiId else extractCmakeFeature "TDESKTOP_API_ID";

  resolvedApiHash =
    assert lib.assertMsg (
      (apiId == null) == (apiHash == null)
    ) "oxigram: apiId and apiHash must either both be set or both be null";
    if apiHash != null then apiHash else extractCmakeFeature "TDESKTOP_API_HASH";

  gstPlugins = with gst_all_1; [
    gstreamer
    gst-plugins-base
    gst-plugins-good
    gst-plugins-bad
    gst-libav
  ];

  macInfoPlist = version: {
    CFBundleDevelopmentRegion = "en";
    CFBundleDisplayName = "Oxigram";
    CFBundleExecutable = "Oxigram";
    CFBundleIconFile = "Oxigram";
    CFBundleIdentifier = "app.oxigram.desktop";
    CFBundleInfoDictionaryVersion = "6.0";
    CFBundleName = "Oxigram";
    CFBundlePackageType = "APPL";
    CFBundleShortVersionString = version;
    CFBundleVersion = version;
    LSApplicationCategoryType = "public.app-category.social-networking";
    LSMinimumSystemVersion = stdenv.hostPlatform.darwinMinVersion or "11.0";
    NSHighResolutionCapable = true;
  };
in
rustPlatform.buildRustPackage (
  finalAttrs:
  {
    pname = "oxigram";
    version = "0.4.0";

    src = fetchFromGitHub {
      owner = "Timon2306";
      repo = "oxigram";
      tag = "v${finalAttrs.version}";
      hash = "sha256-+QBxvsTD/igqbSsnVt8SJgldOHUwmsgPlUnH3OecsNA=";
    };

    patches = [
      ./default-api-keys.patch
    ];

    cargoHash = "sha256-p47Kbin5zNj/Yh4gfSMnMEq29kkxlI400i+IyD/311w=";

    env = {
      OXIGRAM_API_ID = resolvedApiId;
      OXIGRAM_API_HASH = resolvedApiHash;
    };

    cargoBuildFlags = [
      "--package"
      "oxigram-native"
    ]
    ++ lib.optional isLinux "--features=gstreamer";

    nativeBuildInputs = [
      pkg-config
    ]
    ++ lib.optionals isLinux [
      copyDesktopItems
      wrapGAppsHook3
    ];

    buildInputs = [
      sqlite
    ]
    ++ lib.optionals isLinux [
      gtk3
      libayatana-appindicator
      alsa-lib
      fontconfig
      freetype
      dbus
      openssl
      libx11
      libxcb
      libxkbcommon
      wayland
      libGL
      libglvnd
    ]
    ++ lib.optionals isLinux gstPlugins;

    desktopItems = lib.optionals isLinux [
      (makeDesktopItem {
        name = "oxigram";
        desktopName = "Oxigram";
        genericName = "Telegram client";
        comment = finalAttrs.meta.description;
        exec = "oxigram-native";
        icon = "oxigram";
        categories = [
          "Network"
          "InstantMessaging"
        ];
        startupNotify = true;
        startupWMClass = "oxigram-native";
      })
    ];

    postInstall =
      lib.optionalString isLinux ''
        install -Dm644 native/icons/32x32.png $out/share/icons/hicolor/32x32/apps/oxigram.png
        install -Dm644 native/icons/64x64.png $out/share/icons/hicolor/64x64/apps/oxigram.png
        install -Dm644 native/icons/128x128.png $out/share/icons/hicolor/128x128/apps/oxigram.png
        install -Dm644 native/icons/128x128@2x.png $out/share/icons/hicolor/256x256/apps/oxigram.png
        install -Dm644 native/icons/icon.png $out/share/icons/hicolor/512x512/apps/oxigram.png
      ''
      + lib.optionalString isDarwin ''
        app="$out/Applications/Oxigram.app"
        mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"

        mv "$out/bin/oxigram-native" "$app/Contents/MacOS/Oxigram"
        ln -s "../Applications/Oxigram.app/Contents/MacOS/Oxigram" "$out/bin/oxigram-native"

        install -Dm644 native/icons/icon.icns "$app/Contents/Resources/Oxigram.icns"
        printf '%s\n' ${
          lib.escapeShellArg (lib.generators.toPlist { escape = true; } (macInfoPlist finalAttrs.version))
        } > "$app/Contents/Info.plist"
      '';

    preFixup = lib.optionalString isLinux ''
      gappsWrapperArgs+=(
        --prefix GST_PLUGIN_SYSTEM_PATH_1_0 : "${
          lib.makeSearchPathOutput "lib" "lib/gstreamer-1.0" gstPlugins
        }"
      )
    '';

    passthru.updateScript = writeShellApplication {
      name = "update-oxigram";
      runtimeInputs = [
        coreutils
        git
        gnused
        nix-update
      ];
      text = ''
        set -euo pipefail
        root=$(git rev-parse --show-toplevel)
        cd "$root"
        export UPDATE_NIX_ATTR_PATH="oxigram"

        # Upstream also publishes malformed `untagged-*` tags in its release
        # feed. Select only the semantic v-tags used by the package pin.
        version=$(git ls-remote --tags --refs https://github.com/Timon2306/oxigram.git 'refs/tags/v*' \
          | sed -nE 's#.*refs/tags/v([0-9]+\.[0-9]+\.[0-9]+)$#\1#p' \
          | sort -V \
          | tail -n 1)
        if [ -z "$version" ]; then
          echo "oxigram: no semantic v-tag found upstream" >&2
          exit 1
        fi

        exec nix-update --flake --version "$version" oxigram "$@"
      '';
    };

    meta = {
      description = "Native Telegram desktop client written in Rust with a Slint UI";
      homepage = "https://github.com/Timon2306/oxigram";
      changelog = "https://github.com/Timon2306/oxigram/releases/tag/v${finalAttrs.version}";
      license = lib.licenses.mit;
      mainProgram = "oxigram-native";
      platforms = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];
      sourceProvenance = [ lib.sourceTypes.fromSource ];
    };
  }
  // lib.optionalAttrs isDarwin {
    # The proxy bridge test binds local loopback sockets. That is the only part
    # of the upstream test suite the Darwin build sandbox blocks.
    __darwinAllowLocalNetworking = true;
  }
)
