{
  lib,
  stdenv,
  buildDotnetModule,
  dotnetCorePackages,
  fetchFromGitHub,
  fetchurl,
  makeDesktopItem,
  copyDesktopItems,
  perl,
  tdlib,
  telegram-desktop,
  apiId ? null,
  apiHash ? null,
  nix-update,
  writeShellApplication,
  nix,
  git,
  coreutils,
  mpv-unwrapped,
  libpulseaudio,
  libx11,
  libxcb,
  libxcursor,
  libxext,
  libxfixes,
  libxi,
  libxrandr,
  libglvnd,
  vulkan-loader,
  fontconfig,
  freetype,
  harfbuzz,
  openssl,
  zlib,
  glib,
  xdg-utils,
  xvfb-run,
  icu,
  python3,
}:

let
  inherit (stdenv.hostPlatform) isLinux;
  shlibExt = stdenv.hostPlatform.extensions.sharedLibrary;

  tdApi = fetchurl {
    url = "https://raw.githubusercontent.com/tdlib/td/efc8bd090f5e26358dab9019714202c79ce5723e/td/generate/scheme/td_api.tl";
    hash = "sha256-wWLymbr9nh70PjOJS3vmQeANSlyFCqg51Pn+t8TQCm0=";
  };

  grammars = fetchurl {
    url = "https://raw.githubusercontent.com/FrayxRulez/libprisma/94640c63c20eacdf70e37e23198d9ab53c802ebd/libprisma/grammars.dat";
    hash = "sha256-pJ2CgNqG9c1GIFKwpvX/Vf6PZwhUlekfFRrCGgY49YM=";
  };

  # Reuse nixpkgs's telegram-desktop API credentials by default (strings only,
  # without adding telegram-desktop to the build or runtime closure).
  telegramCmakeFlag =
    name:
    let
      matches = builtins.filter (x: x != null) (
        map (builtins.match "-D${name}(:[A-Z]+)?=(.+)") telegram-desktop.unwrapped.cmakeFlags
      );
    in
    assert lib.assertMsg (matches != [ ]) "unigram: ${name} missing from telegram-desktop cmakeFlags";
    builtins.elemAt (builtins.head matches) 1;

  apiCreds =
    assert lib.assertMsg (
      (apiId == null) == (apiHash == null)
    ) "unigram: apiId and apiHash must either both be set or both be null";
    {
      id = if apiId != null then toString apiId else telegramCmakeFlag "TDESKTOP_API_ID";
      hash = if apiHash != null then apiHash else telegramCmakeFlag "TDESKTOP_API_HASH";
    };

  runtimeTools = [
    (lib.getBin glib)
    xdg-utils
  ];
in
buildDotnetModule (finalAttrs: {
  pname = "unigram";
  # Unigram 13.5 is the source revision this Uno head is ported against.
  version = "13.5";

  src = fetchFromGitHub {
    owner = "TelegramMessenger";
    repo = "Unigram";
    tag = "v${finalAttrs.version}";
    hash = "sha256-3OCK1JJ3dUPtpIq383D9EqaQE6OjbTUnyfVET4JS4ME=";
  };

  projectFile = "Telegram.Linux/Telegram.Linux.csproj";
  dotnet-sdk = dotnetCorePackages.sdk_10_0;
  dotnet-runtime = dotnetCorePackages.runtime_10_0;
  nugetDeps = ./deps.json;
  executables = [ "Unigram" ];

  patches = [
    ./port/shared.patch
    ./port/stock-tdjson.patch
    ./port/qr-code-rendering.patch
    ./port/navigation-transitions.patch
    ./port/uno-layout-and-expressions.patch
    ./port/composition-animation-fixes.patch
  ];

  postPatch = ''
    chmod -R u+w .
    cp -a ${./port/Telegram.Linux} Telegram.Linux
    cp -a ${./port/shared}/. .
    chmod -R u+w Telegram Telegram.Linux

    mkdir -p Libraries/tdjson Libraries/libprisma/libprisma
    cp ${tdApi} Libraries/tdjson/td_api.tl
    cp ${grammars} Libraries/libprisma/libprisma/grammars.dat
    cp ${./port/Constants.Secret.cs} Telegram/Constants.Secret.cs

    # Uno on desktop uses Microsoft.UI.* namespaces for XAML/composition/input
    # while keeping Windows.UI.Core and other Windows.UI.Text projection types.
    LC_ALL=C find Telegram -type f \( -name '*.cs' -o -name '*.xaml' \) -print0 \
      | xargs -0 perl -pi -e '
        s/Windows\.UI\.(Xaml|Composition|Colors|Dispatching|Input)/Microsoft.UI.$1/g;
        s/Windows\.UI\.Text\.(FontWeights|ITextCharacterFormat|ITextRange|TextGetOptions|TextRangeUnit|TextSetOptions|UnderlineType)/Microsoft.UI.Text.$1/g;
      '
  '';

  nativeBuildInputs = [
    perl
  ]
  ++ lib.optionals isLinux [
    copyDesktopItems
  ];

  # libxcursor is dlopen'd by libX11's XCreateFontCursor; without it Xlib falls
  # back to the unscaled legacy X11 bitmap cursor font (including right-pointing
  # XC_arrow instead of the desktop cursor theme).
  runtimeDeps = lib.optionals isLinux [
    libpulseaudio
    libx11
    libxcb
    libxcursor
    libxext
    libxfixes
    libxi
    libxrandr
    libglvnd
    vulkan-loader
    fontconfig
    freetype
    harfbuzz
    openssl
    zlib
  ];

  makeWrapperArgs = [
    "--set"
    "TDJSON_PATH"
    "${lib.getLib tdlib}/lib/libtdjson${shlibExt}"
    "--set"
    "MPV_PATH"
    "${lib.getLib mpv-unwrapped}/lib/libmpv${shlibExt}"
    "--set-default"
    "UNIGRAM_API_ID"
    apiCreds.id
    "--set-default"
    "UNIGRAM_API_HASH"
    apiCreds.hash
  ]
  ++ lib.optionals isLinux [
    "--suffix"
    "PATH"
    ":"
    (lib.makeBinPath runtimeTools)
  ];

  # Disable Uno.Resizetizer's native-runtime staging target after NuGet restore:
  # it tries to copy Skia/HarfBuzz into the read-only Nix store NuGet cache.
  preBuild = ''
    perl -0pi -e 's#</Project>#  <Import Project="${./port/NoResizetizer.targets}" />\n</Project>#' \
      Telegram.Linux/obj/Telegram.Linux.csproj.nuget.g.targets
  '';

  desktopItems = lib.optionals isLinux [
    (makeDesktopItem {
      name = "org.unigram.linux";
      exec = "unigram %u";
      icon = "org.unigram.linux";
      desktopName = "Unigram";
      genericName = "Telegram client";
      categories = [
        "Network"
        "InstantMessaging"
        "Chat"
      ];
      mimeTypes = [
        "x-scheme-handler/tg"
        "x-scheme-handler/tonsite"
        "application/x-unigram-theme"
      ];
      startupWMClass = "Unigram";
    })
  ];

  postInstall = ''
    mkdir -p $out/bin
    if [ ! -e "$out/bin/${finalAttrs.pname}" ]; then
      ln -s Unigram "$out/bin/${finalAttrs.pname}"
    fi
  ''
  + lib.optionalString isLinux ''
    install -Dm644 Telegram/Assets/Logos/StoreLogo.scale-200.png \
      $out/share/icons/hicolor/96x96/apps/org.unigram.linux.png
    install -Dm644 /dev/stdin $out/share/mime/packages/org.unigram.linux.xml <<'EOF'
    <?xml version="1.0" encoding="UTF-8"?>
    <mime-info xmlns="http://www.freedesktop.org/standards/shared-mime-info">
      <mime-type type="application/x-unigram-theme">
        <comment>Unigram theme</comment>
        <glob pattern="*.unigram-theme"/>
        <sub-class-of type="text/plain"/>
      </mime-type>
    </mime-info>
    EOF
  '';

  doInstallCheck = isLinux;
  nativeInstallCheckInputs = lib.optionals isLinux [
    xvfb-run
    (python3.withPackages (p: [
      p.pillow
      p.zxing-cpp
    ]))
  ];
  installCheckPhase = lib.optionalString isLinux ''
    runHook preInstallCheck

    for font in \
      Uno.Fonts.Fluent/Fonts/uno-fluentui-assets.ttf \
      Uno.Fonts.OpenSans/Fonts/OpenSans.ttf \
      Assets/Fonts/Telegram.ttf; do
      test -f "$out/lib/${finalAttrs.pname}/$font"
    done
    grep -q "${lib.getLib libxcursor}/lib" "$out/bin/Unigram"

    (
      set -euo pipefail
      tmp_home=$(mktemp -d)
      trap 'rm -rf "$tmp_home"' EXIT
      log="$tmp_home/startup.log"

      csc=$(find -L "${finalAttrs.dotnet-sdk}/share/dotnet/sdk" -name csc.dll | head -n1)
      ref_dir=$(find -L "${finalAttrs.dotnet-sdk}/share/dotnet/packs/Microsoft.NETCore.App.Ref" -path '*/ref/net10.0' | head -n1)
      test -f "$csc"
      test -d "$ref_dir"

      app_dir="$out/lib/${finalAttrs.pname}"
      refs=()
      for dll in "$ref_dir"/*.dll; do
        refs+=("-r:$dll")
      done

      run_check() {
        local name="$1"
        shift
        dotnet "$csc" -nologo -nowarn:CS1701 -target:exe -out:"$tmp_home/$name.dll" \
          "''${refs[@]}" \
          -r:"$app_dir/Unigram.dll" \
          -r:"$app_dir/SkiaSharp.dll" \
          -r:"$app_dir/Uno.UI.dll" \
          -r:"$app_dir/Uno.dll" \
          -r:"$app_dir/Uno.Foundation.dll" \
          -r:"$app_dir/Uno.UI.Composition.dll" \
          -r:"$app_dir/Uno.UI.Dispatching.dll" \
          "${./port/checks}/$name.cs"

        HOME="$tmp_home" XDG_DATA_HOME="$tmp_home/.local/share" XDG_CONFIG_HOME="$tmp_home/.config" \
        LD_LIBRARY_PATH="$app_dir:${lib.getLib icu}/lib" \
          dotnet exec \
            --depsfile "$app_dir/Unigram.deps.json" \
            --runtimeconfig "$app_dir/Unigram.runtimeconfig.json" \
            --additionalprobingpath "$app_dir" \
            "$tmp_home/$name.dll" "$@"
      }

      run_check QrCheck "$tmp_home/qr.png"
      python3 - "$tmp_home/qr.png" <<'PYEOF'
    import sys, zxingcpp
    from PIL import Image

    img = Image.open(sys.argv[1])
    expected = "tg://login?token=AQHgeRdrov3g3jwHe8T7vwKQCUCEmfKiw9FxPIInbRh22w"
    for binarizer in (zxingcpp.Binarizer.LocalAverage, zxingcpp.Binarizer.GlobalHistogram):
        results = zxingcpp.read_barcodes(img, binarizer=binarizer, try_downscale=False)
        assert len(results) == 1 and results[0].text == expected, f"QR decode failed for {binarizer}: {results}"
    PYEOF

      run_check NavCheck
      run_check LayoutExprCheck

      xvfb-run -a bash -c '
        set -euo pipefail
        HOME="$1" XDG_DATA_HOME="$1/.local/share" XDG_CONFIG_HOME="$1/.config" \
          "$2" >"$3" 2>&1 &
        pid=$!
        for _ in $(seq 1 150); do
          if grep -q "CurrentState changed to Running" "$3" 2>/dev/null; then
            sleep 1
            kill "$pid" 2>/dev/null || true
            wait "$pid" 2>/dev/null || true
            exit 0
          fi
          kill -0 "$pid" 2>/dev/null || { wait "$pid" || true; cat "$3" >&2; exit 1; }
          sleep 0.2
        done
        kill "$pid" 2>/dev/null || true
        cat "$3" >&2
        exit 1
      ' _ "$tmp_home" "$out/bin/${finalAttrs.pname}" "$log"

      if ! grep -q "SingleInstance.cs" "$log" \
        || ! grep -q "Telegram.Views.Authorization.AuthorizationPage" "$log" \
        || grep -vE 'unigram-native|libunigram-native|is not usable' "$log" | grep -qE "setTdlibParameters failed|Unhandled exception|NullReferenceException|NotImplementedException|Unable to set property|Failed to load FontEntry|No such file or directory|Couldn't statically resolve resource|Couldn't get OverlappedPresenterState|WindowContext\.get_Current"; then
        cat "$log" >&2
        exit 1
      fi

      for forbidden in \
        "$tmp_home/.local/share/applications" \
        "$tmp_home/.local/share/icons" \
        "$tmp_home/.local/share/dbus-1" \
        "$tmp_home/.local/share/mime" \
        "$tmp_home/.config/mimeapps.list"; do
        if [ -e "$forbidden" ]; then
          echo "Unexpected runtime desktop integration artifact: $forbidden" >&2
          exit 1
        fi
      done
    )

    runHook postInstallCheck
  '';

  passthru.updateScript = writeShellApplication {
    name = "update-unigram";
    runtimeInputs = [
      coreutils
      git
      nix
      nix-update
    ];
    text = ''
      root=$(git rev-parse --show-toplevel)
      cd "$root"
      pkg="$root/by-name/un/unigram/package.nix"
      backup=$(mktemp)
      trap 'rm -f "$backup"' EXIT
      cp "$pkg" "$backup"

      if nix-update --flake --version=stable unigram "$@" \
        && nix build "$root#unigram" --no-link; then
        exit 0
      fi

      echo "unigram update failed to build; restoring previous pin" >&2
      cp "$backup" "$pkg"
      exit 1
    '';
  };

  meta = {
    description = "Uno Platform/Skia desktop port of Unigram for Linux and macOS";
    homepage = "https://github.com/TelegramMessenger/Unigram";
    license = lib.licenses.gpl3Only;
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "x86_64-darwin"
      "aarch64-darwin"
    ];
    mainProgram = "unigram";
  };
})
