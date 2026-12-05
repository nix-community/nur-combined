{
  lib,
  stdenv,
  fetchzip,
  callPackage,

  autoPatchelfHook,
  copyDesktopItems,
  makeDesktopItem,
  makeWrapper,

  brotli,
  bzip2,
  dotnetCorePackages,
  expat,
  fontconfig,
  freetype,
  glib,
  graphite2,
  gtk3,
  harfbuzz,

  libglvnd,

  libice,
  libpng,
  libsm,
  libx11,
  libxcomposite,
  libxcursor,
  libxdamage,
  libxext,
  libxfixes,
  libxi,
  libxrandr,
  libxrender,
  libxtst,

  nss,
  pcre2,
  wayland,
  zlib,
}:

let
  current = lib.trivial.importJSON ./version.json;

  pname = "watt-toolkit";
  version = current.version;

  dotnetRuntime = dotnetCorePackages.aspnetcore_10_0;

  runtimeDependencies = [
    brotli
    bzip2
    expat
    fontconfig
    freetype
    glib
    graphite2
    gtk3
    harfbuzz

    libglvnd

    libice
    libpng
    libsm
    libx11
    libxcomposite
    libxcursor
    libxdamage
    libxext
    libxfixes
    libxi
    libxrandr
    libxrender
    libxtst

    nss
    pcre2
    stdenv.cc.cc.lib
    wayland
    zlib
  ];

  libraryPath = lib.makeLibraryPath runtimeDependencies;

in

stdenv.mkDerivation {
  inherit pname version;

  src = fetchzip {
    url = "https://github.com/BeyondDimension/SteamTools/releases/download/${version}/${current.asset-name}";
    hash = current.hash;
    stripRoot = false;
  };

  nativeBuildInputs = [
    autoPatchelfHook
    copyDesktopItems
    makeWrapper
  ];

  buildInputs = runtimeDependencies ++ [
    dotnetRuntime
  ];

  desktopItems = [
    (makeDesktopItem {
      name = "net.steampp.app";
      desktopName = "Watt Toolkit";
      exec = "watt-toolkit";
      icon = "net.steampp.app";
      categories = [ "Network" ];
    })
  ];

  installPhase = ''
    runHook preInstall

    appdir=$out/lib/watt-toolkit
    install -d $appdir

    if [ -f Steam++ ]; then
      # 3.3.0+ AOT: self-contained binary plus its native libraries, modules
      # and helper scripts, all loaded relative to the binary.
      cp -r Steam++ *.so modules script $appdir/
    else
      # Legacy dotnet layout (< 3.3.0).
      cp -r assemblies $appdir/
      cp -r modules $appdir/
      cp native/linux-x64/* $appdir/assemblies/

      ln -s ${dotnetRuntime}/bin/dotnet $appdir/dotnet
      ln -s $appdir/dotnet $appdir/Steam++
    fi

    install -Dm644 \
      Icons/Watt-Toolkit.png \
      $out/share/icons/hicolor/512x512/apps/net.steampp.app.png

    runHook postInstall
  '';

  postFixup = ''
    wrapperFlags=()
    ${lib.optionalString (lib.versionOlder version "3.3") ''
      wrapperFlags+=(
        --add-flags "$out/lib/watt-toolkit/assemblies/Steam++.dll"
        --set DOTNET_ROOT "${dotnetRuntime}"
      )
    ''}
    wrapperFlags+=(--prefix LD_LIBRARY_PATH : "${libraryPath}")

    makeWrapper $out/lib/watt-toolkit/Steam++ $out/bin/watt-toolkit "''${wrapperFlags[@]}"
  '';

  passthru.updateScript =
    let
      versionFile = "pkgs/watt-toolkit/version.json";
    in
    callPackage ../../utils/update.nix {
      inherit versionFile;
      pname = "watt-toolkit";
      updateMethod = "none";
      fetchMetaCommand = "${lib.getExe (
        callPackage ../../utils/json.nix {
          preScript = ''
            AUTH_HEADER=()
            [ -n "''${GITHUB_TOKEN:-}" ] && AUTH_HEADER=(-H "Authorization: Bearer $GITHUB_TOKEN")
            VERSION=$(curl -fsSL "''${AUTH_HEADER[@]}" https://api.github.com/repos/BeyondDimension/SteamTools/releases/latest | jq -er '.tag_name | ltrimstr("v")')
            CURRENT_VERSION=$(jq -r '.version' "${versionFile}" 2>/dev/null || echo "0.0.0")

            if [ "$(echo -e "$CURRENT_VERSION\n$VERSION" | sort -V | head -n1)" = "$CURRENT_VERSION" ] && [ "$CURRENT_VERSION" != "$VERSION" ]; then
              echo "[*] New version available: $VERSION → Updating..." >&2
            else
              echo "[*] Already up to date ($CURRENT_VERSION)" >&2
              cat "${versionFile}"
              exit 0
            fi

            # Upstream renamed the Linux x64 asset to a "_aot" variant in 3.3.0.
            # Pick the right asset name from the release metadata instead of
            # hardcoding a name that changes between releases.
            ASSET_NAME=$(curl -fsSL "''${AUTH_HEADER[@]}" "https://api.github.com/repos/BeyondDimension/SteamTools/releases/tags/''${VERSION}" \
              | jq -er --arg v "''${VERSION}" '[.assets[].name | select(test("^Steam\\+\\+_v\($v)_linux_x64(_aot)?\\.tgz$"))] | first // empty')
            if [ -z "$ASSET_NAME" ]; then
              echo "[!] No Linux x64 .tgz asset found for $VERSION" >&2
              exit 1
            fi
            echo "[*] Asset: $ASSET_NAME" >&2

            URL="https://github.com/BeyondDimension/SteamTools/releases/download/''${VERSION}/''${ASSET_NAME}"

            echo "[*] Prefetching x86_64 hash..." >&2
            HASH=$(nix-prefetch-url --unpack "$URL" --type sha256 | xargs nix-hash --to-sri --type sha256)
          '';
          commands = {
            version = "echo $VERSION";
            asset-name = "echo $ASSET_NAME";
            hash = "echo $HASH";
          };
        }
      )}";
    };

  meta = {
    description = "Open-source, cross-platform multifunctional toolkit for Steam";
    homepage = "https://steampp.net/";
    license = lib.licenses.gpl3Only;
    mainProgram = "watt-toolkit";
    maintainers = with lib.maintainers; [ lonerOrz ];
    platforms = [ "x86_64-linux" ];
  };
}
