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
  libglvnd,
  fontconfig,
  freetype,
  harfbuzz,
  openssl,
  zlib,
  icu,
}:

let
  # Unigram 12.10.2 is the source revision this Uno head was ported against.
  # Replacing the patch or bumping upstream requires rebasing the desktop head
  # and regenerating the TDLib schema pin together.
  version = "12.10.2";
  src = fetchFromGitHub {
    owner = "TelegramMessenger";
    repo = "Unigram";
    tag = "v${version}";
    hash = "sha256-kb2tQo6pee1LZRXvEcxs4r2cwi8Bs6Inaoq5TlKeBt4=";
  };

  tdlibRev = "bc9c263e2bfee06aaab41e82db51a103376030bc";
  tdApi = fetchurl {
    url = "https://raw.githubusercontent.com/tdlib/td/${tdlibRev}/td/generate/scheme/td_api.tl";
    hash = "sha256-mLIVQwZuASRiO3029klu84z4bp+YJa7c3Y4lJ2M/7kw=";
  };

  libprismaRev = "5dd5b637809e4ddce6a41dd29c0c9ca5aadab3f2";
  grammars = fetchurl {
    url = "https://raw.githubusercontent.com/FrayxRulez/libprisma/${libprismaRev}/libprisma/grammars.dat";
    hash = "sha256-Vv34BfSp/vj17ZcAbxgAXWsHOY2LKENMLTqjlWTmcVs=";
  };

  runtimeDeps = [
    tdlib
    mpv
    libpulseaudio
    libx11
    libxcb
    libglvnd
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
