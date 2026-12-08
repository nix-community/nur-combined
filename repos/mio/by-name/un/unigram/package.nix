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
  mpv,
  libpulseaudio,
  libx11,
  libxcb,
  libxcursor,
  libxext,
  libxfixes,
  libxi,
  libxrandr,
  libxtst,
  libglvnd,
  vulkan-loader,
  fontconfig,
  freetype,
  harfbuzz,
  openssl,
  zlib,
  glib,
  desktop-file-utils,
  shared-mime-info,
  xdg-utils,
  xvfb-run,
}:

let
  inherit (stdenv.hostPlatform) isLinux;

  tdApi = fetchurl {
    url = "https://raw.githubusercontent.com/tdlib/td/b29c8c09a51ca05c7e74b075be5a275c597a0e32/td/generate/scheme/td_api.tl";
    hash = "sha256-458TYFs9nEj1ZBqK5gFfFFulBv1YhNzk7lnqHiEwi6s=";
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
    desktop-file-utils
    shared-mime-info
    xdg-utils
  ];
in
buildDotnetModule (finalAttrs: {
  pname = "unigram";
  # Unigram 13.3.1 is the source revision this Uno head is ported against.
  version = "13.3.1";

  src = fetchFromGitHub {
    owner = "TelegramMessenger";
    repo = "Unigram";
    tag = "v${finalAttrs.version}";
    hash = "sha256-aDw7XGJwfS9FvNBV/cMac4h3ZydOubwP0sCgoja1RyA=";
  };

  projectFile = "Telegram.Linux/Telegram.Linux.csproj";
  dotnet-sdk = dotnetCorePackages.sdk_10_0;
  dotnet-runtime = dotnetCorePackages.runtime_10_0;
  nugetDeps = ./deps.json;
  executables = [ "Unigram" ];

  patches = [
    ./port/shared.patch
    ./port/stock-tdjson.patch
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
    copyDesktopItems
    perl
  ];

  # libxcursor is dlopen'd by libX11's XCreateFontCursor; without it Xlib falls
  # back to the unscaled legacy X11 bitmap cursor font (including right-pointing
  # XC_arrow instead of the desktop cursor theme).
  runtimeDeps = lib.optionals isLinux [
    mpv
    libpulseaudio
    libx11
    libxcb
    libxcursor
    libxext
    libxfixes
    libxi
    libxrandr
    libxtst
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
    "${lib.getLib tdlib}/lib/libtdjson${stdenv.hostPlatform.extensions.sharedLibrary}"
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
    "--set-default"
    "UNIGRAM_NO_DESKTOP_ENTRY"
    "1"
  ];

  # Disable Uno.Resizetizer's native-runtime staging target after NuGet restore:
  # it tries to copy Skia/HarfBuzz into the read-only Nix store NuGet cache.
  preBuild = ''
    perl -0pi -e 's#</Project>#  <Import Project="${./port/NoResizetizer.targets}" />\n</Project>#' \
      Telegram.Linux/obj/Telegram.Linux.csproj.nuget.g.targets
  '';

  desktopItems = [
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
    ln -s Unigram $out/bin/${finalAttrs.pname}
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
  nativeInstallCheckInputs = lib.optionals isLinux [ xvfb-run ];
  installCheckPhase = lib.optionalString isLinux ''
    runHook preInstallCheck

    for font in \
      Uno.Fonts.Fluent/Fonts/uno-fluentui-assets.ttf \
      Uno.Fonts.OpenSans/Fonts/OpenSans.ttf \
      Assets/Fonts/Telegram.ttf; do
      test -f "$out/lib/${finalAttrs.pname}/$font"
    done
    grep -q "${lib.getLib libxcursor}/lib" "$out/bin/Unigram"

    tmp_home=$(mktemp -d)
    trap 'rm -rf "$tmp_home"' EXIT
    log="$tmp_home/startup.log"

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
      || grep -qE "setTdlibParameters failed|Unhandled exception|NullReferenceException|Failed to load FontEntry|No such file or directory|Couldn't statically resolve resource|Couldn't get OverlappedPresenterState|WindowContext\.get_Current" "$log"; then
      cat "$log" >&2
      exit 1
    fi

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
