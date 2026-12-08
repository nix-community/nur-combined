{
  lib,
  stdenv,
  buildDotnetModule,
  dotnetCorePackages,
  fetchFromGitHub,
  fetchurl,
  makeWrapper,
  makeDesktopItem,
  copyDesktopItems,
  perl,
  tdlib,
  nix-update,
  writeShellApplication,
  nix,
  git,
  coreutils,
  mpv,
  libpulseaudio,
  libx11,
  libxcb,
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
  icu,
  xvfb-run,
}:

let
  # Unigram 13.3.1 is the source revision this Uno head is ported against.
  # Replacing the patch or bumping upstream requires rebasing the desktop head
  # and regenerating the TDLib schema pin together.
  version = "13.3.1";
  src = fetchFromGitHub {
    owner = "TelegramMessenger";
    repo = "Unigram";
    tag = "v${version}";
    hash = "sha256-aDw7XGJwfS9FvNBV/cMac4h3ZydOubwP0sCgoja1RyA=";
  };

  tdlibRev = "b29c8c09a51ca05c7e74b075be5a275c597a0e32";
  tdApi = fetchurl {
    url = "https://raw.githubusercontent.com/tdlib/td/${tdlibRev}/td/generate/scheme/td_api.tl";
    hash = "sha256-458TYFs9nEj1ZBqK5gFfFFulBv1YhNzk7lnqHiEwi6s=";
  };

  libprismaRev = "94640c63c20eacdf70e37e23198d9ab53c802ebd";
  grammars = fetchurl {
    url = "https://raw.githubusercontent.com/FrayxRulez/libprisma/${libprismaRev}/libprisma/grammars.dat";
    hash = "sha256-pJ2CgNqG9c1GIFKwpvX/Vf6PZwhUlekfFRrCGgY49YM=";
  };

  runtimeDeps = [
    tdlib
    mpv
    libpulseaudio
    libx11
    libxcb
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
    icu
  ];
in
buildDotnetModule rec {
  pname = "unigram-desktop";
  inherit version src;

  projectFile = "Telegram.Linux/Telegram.Linux.csproj";
  dotnet-sdk = dotnetCorePackages.sdk_10_0;
  dotnet-runtime = dotnetCorePackages.runtime_10_0;
  nugetDeps = ./deps.json;
  executables = [ "Unigram" ];
  preBuild = ''
    perl -0pi -e 's#</Project>#  <Import Project="${./port/NoResizetizer.targets}" />\n</Project>#' \
      Telegram.Linux/obj/Telegram.Linux.csproj.nuget.g.targets
  '';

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

    # The port is shared with the Windows head. Uno on desktop uses the MUX
    # namespaces for XAML, composition, dispatcher and pointer input, while
    # Windows.UI.Text and Windows.UI.Core remain the projection types used by
    # Uno's Skia renderer.
    LC_ALL=C find Telegram -type f \( -name '*.cs' -o -name '*.xaml' \) -print0 \
      | xargs -0 perl -pi -e '
        s/Windows\.UI\.Xaml/Microsoft.UI.Xaml/g;
        s/Windows\.UI\.Composition/Microsoft.UI.Composition/g;
        s/Windows\.UI\.Colors/Microsoft.UI.Colors/g;
        s/Windows\.UI\.Dispatching/Microsoft.UI.Dispatching/g;
        s/Windows\.UI\.Input/Microsoft.UI.Input/g;
        s/Windows\.UI\.Text\.FontWeights/Microsoft.UI.Text.FontWeights/g;
        s/Windows\.UI\.Text\.ITextCharacterFormat/Microsoft.UI.Text.ITextCharacterFormat/g;
        s/Windows\.UI\.Text\.ITextRange/Microsoft.UI.Text.ITextRange/g;
        s/Windows\.UI\.Text\.TextGetOptions/Microsoft.UI.Text.TextGetOptions/g;
        s/Windows\.UI\.Text\.TextRangeUnit/Microsoft.UI.Text.TextRangeUnit/g;
        s/Windows\.UI\.Text\.TextSetOptions/Microsoft.UI.Text.TextSetOptions/g;
        s/Windows\.UI\.Text\.UnderlineType/Microsoft.UI.Text.UnderlineType/g;
        s/using:Windows\.UI\.Xaml/using:Microsoft.UI.Xaml/g;
      '
  '';

  nativeBuildInputs = [
    copyDesktopItems
    makeWrapper
    perl
  ];

  # Disable Uno.Resizetizer's native-runtime staging target after NuGet has
  # unpacked the package. It copies Skia/HarfBuzz into a read-only fallback
  # package directory on Nix; the app receives those assets through its normal
  # NuGet runtime items instead.
  desktopItems = [
    (makeDesktopItem {
      name = pname;
      exec = "unigram-desktop";
      icon = pname;
      desktopName = "Unigram";
      genericName = "Telegram client";
      categories = [
        "Network"
        "Chat"
      ];
      startupWMClass = "Unigram";
    })
  ];

  postInstall = ''
    mkdir -p $out/bin
    install -Dm644 Telegram/Assets/Logos/StoreLogo.scale-200.png \
      $out/share/icons/hicolor/96x96/apps/${pname}.png
    ln -s Unigram $out/bin/${pname}
  '';

  postFixup = ''
    tdjson="$out/lib/${pname}/libtdjson${lib.optionalString stdenv.hostPlatform.isDarwin ".dylib"}${lib.optionalString stdenv.hostPlatform.isLinux ".so"}"
    install -Dm755 ${lib.getLib tdlib}/lib/libtdjson${lib.optionalString stdenv.hostPlatform.isDarwin ".dylib"}${lib.optionalString stdenv.hostPlatform.isLinux ".so"} "$tdjson"
    wrapProgram $out/bin/Unigram \
      --set TDJSON_PATH "$tdjson" \
      ${lib.optionalString stdenv.hostPlatform.isLinux ''
        --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath runtimeDeps}
      ''}
  '';

  doInstallCheck = stdenv.hostPlatform.isLinux;
  nativeInstallCheckInputs = lib.optionals stdenv.hostPlatform.isLinux [ xvfb-run ];
  installCheckPhase = ''
    runHook preInstallCheck

    tmp_home="$(mktemp -d)"
    trap 'rm -rf "$tmp_home"' EXIT
    log="$tmp_home/startup.log"

    xvfb-run -a bash -c '
      set -euo pipefail
      HOME="$1" XDG_DATA_HOME="$1/.local/share" XDG_CONFIG_HOME="$1/.config" \
        "$2" >"$3" 2>&1 &
      pid=$!
      for _ in $(seq 1 150); do
        if grep -q "CurrentState changed to Running" "$3" 2>/dev/null; then
          kill "$pid" 2>/dev/null || true
          wait "$pid" 2>/dev/null || true
          exit 0
        fi
        if ! kill -0 "$pid" 2>/dev/null; then
          wait "$pid" || true
          cat "$3" >&2
          exit 1
        fi
        sleep 0.2
      done
      kill "$pid" 2>/dev/null || true
      cat "$3" >&2
      exit 1
    ' _ "$tmp_home" "$out/bin/${pname}" "$log"

    grep -q "SingleInstance.cs" "$log"
    ! grep -q "Unhandled exception" "$log"

    runHook postInstallCheck
  '';

  passthru.updateScript = writeShellApplication {
    name = "update-unigram-desktop";
    runtimeInputs = [
      coreutils
      git
      nix
      nix-update
    ];
    text = ''
      set -euo pipefail
      root=$(git rev-parse --show-toplevel)
      package="$root/by-name/un/unigram-desktop/package.nix"
      backup="$(mktemp)"
      trap 'rm -f "$backup"' EXIT
      cp "$package" "$backup"

      export UPDATE_NIX_ATTR_PATH="unigram-desktop"
      if nix-update --version=stable unigram-desktop "$@" \
        && nix build "$root#unigram-desktop" --no-link; then
        exit 0
      fi

      echo "unigram-desktop update failed to build; restoring the previous pin" >&2
      cp "$backup" "$package"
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
    mainProgram = "unigram-desktop";
  };
}
