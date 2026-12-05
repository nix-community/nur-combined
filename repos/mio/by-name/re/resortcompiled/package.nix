{
  lib,
  stdenvNoCC,
  llvmPackages,
  abseil-cpp,
  alsa-lib,
  cmake,
  copyDesktopItems,
  dbus,
  dotnetCorePackages,
  fetchFromGitHub,
  fetchurl,
  fetchurlAria2,
  fetchzip,
  freetype,
  libdecor,
  libdrm,
  libgbm,
  libglvnd,
  libpng,
  libpulseaudio,
  liburing,
  libusb1,
  libx11,
  libxcursor,
  libxext,
  libxfixes,
  libxi,
  libxkbcommon,
  libxrandr,
  libxscrnsaver,
  libxtst,
  makeDesktopItem,
  makeWrapper,
  ninja,
  nix-update,
  patchelf,
  pipewire,
  pkg-config,
  python3,
  qt6,
  rsync,
  runCommand,
  systemd,
  vulkan-headers,
  vulkan-loader,
  wayland,
  wayland-protocols,
  wayland-scanner,
  writeShellApplication,
  zlib,
  discImage ? fetchurlAria2 {
    url = "https://archive.org/download/wii-sports-resort-eur-en-fr-de-es-it/Wii%20Sports%20Resort%20%28EUR%29%20%28En%2CFr%2CDe%2CEs%2CIt%29.wbfs";
    hash = "sha256-lEpOiMaorqCw2W/n2RHnlVypLhW5navSWBbPlyS1tPU=";
  },
}:

let
  pname = "resortcompiled";
  version = "0.2.3-netplay-preview";

  src = fetchFromGitHub {
    owner = "redluigi323";
    repo = "ResortCompiled";
    tag = "v${version}";
    hash = "sha256-/LDIKnHGj/CeFguRp3Q+XBtXfswFDxHu8JhOXnEWn/g=";
  };

  # Upstream setup.sh pins WiiCompiled and applies patches/wiicompiled/*.patch.
  wiicompiledRev = "a88b7b502b620d38384e39aa7813c4ebae9a1f0c";
  wiicompiledSrc = fetchFromGitHub {
    owner = "patchzyy";
    repo = "wiicompiled";
    rev = wiicompiledRev;
    hash = "sha256-OBFNqlENVDHppoo57KJSbdqjf0wgzis9jinwjZjJvLY=";
  };

  wiicompiled = runCommand "${pname}-wiicompiled-${version}" { } ''
    cp -r --no-preserve=mode ${wiicompiledSrc} "$out"
    cd "$out"
    for p in ${src}/patches/wiicompiled/*.patch; do
      patch -p1 < "$p"
    done
  '';

  dtkVersion = "1.9.1";
  dtk = fetchurl {
    url = "https://github.com/encounter/decomp-toolkit/releases/download/v${dtkVersion}/dtk-linux-x86_64";
    hash = "sha256-cbxTdz4bu4WoKtm4cRGIlNk7OH0uWPF32PP+KRYRphQ=";
    executable = true;
  };

  dolphinRev = "a5e2a0d97307ef146879a6f46a86d728a3ac2e97";
  fontWestern = fetchurl {
    url = "https://raw.githubusercontent.com/dolphin-emu/dolphin/${dolphinRev}/Data/Sys/GC/font_western.bin";
    hash = "sha256-StmRvisKowXwm5Cnn8UPV4M7MLAIiQte8TNsw9nQuuA=";
  };
  fontJapanese = fetchurl {
    url = "https://raw.githubusercontent.com/dolphin-emu/dolphin/${dolphinRev}/Data/Sys/GC/font_japanese.bin";
    hash = "sha256-OPn1nVBbxOLYawGWcGGV8zrXK3/p0CnPJjByzeGdBE8=";
  };

  yamldotnetNupkg = fetchurl {
    url = "https://api.nuget.org/v3-flatcontainer/yamldotnet/15.1.2/yamldotnet.15.1.2.nupkg";
    hash = "sha256-yrvQG/QMIEMOMCv4mtrzWJ5zdFSYEsSRHlkqzSShzts=";
  };

  # Pinned FetchContent sources required by runtime/wsr/CMakeLists.txt and
  # external/wiicompiled/aurora-main so CMake runs fully disconnected.
  mbedtlsSrc = fetchzip {
    url = "https://github.com/Mbed-TLS/mbedtls/releases/download/mbedtls-3.6.7/mbedtls-3.6.7.tar.bz2";
    hash = "sha256-t1ZPeFA3ftKaEIaXQ7RXZEsiOAYK4KSSm55SFr9g17A=";
  };

  dawnPrebuilt = fetchzip {
    url = "https://github.com/theofficialgman/dawn-build/releases/download/v20260603.191052/dawn-linux-x86_64.tar.gz";
    hash = "sha256-aMAe/uvxuP2YYios3uw/PE1pGgQanHoEvpOsEUa+MxI=";
    stripRoot = false;
  };

  sdl3Src = fetchzip {
    url = "https://github.com/libsdl-org/SDL/releases/download/release-3.4.4/SDL3-3.4.4.tar.gz";
    hash = "sha256-jTeWYpFwYvtH7OMRlyR9KiKDFdf9plOOvMGl7Hzsi7I=";
  };

  xxhashSrc = fetchzip {
    url = "https://github.com/Cyan4973/xxHash/archive/refs/tags/v0.8.4.tar.gz";
    hash = "sha256-YbWK23lU2/DiKQFPWioMHLgEt8vBtDpjBakT9ds3XpI=";
  };

  fmtSrc = fetchzip {
    url = "https://github.com/fmtlib/fmt/archive/refs/tags/11.1.4.tar.gz";
    hash = "sha256-sUbxlYi/Aupaox3JjWFqXIjcaQa0LFjclQAOleT+FRA=";
  };

  imguiSrc = fetchzip {
    url = "https://github.com/ocornut/imgui/archive/refs/tags/v1.91.9b-docking.tar.gz";
    hash = "sha256-mQOJ6jCN+7VopgZ61yzaCnt4R1QLrW7+47xxMhFRHLQ=";
  };

  sqlite3Src = fetchzip {
    url = "https://sqlite.org/2026/sqlite-amalgamation-3510300.zip";
    hash = "sha256-pNMR8zxaaqfAzQ0AQBOXMct4usdjey1Q0Gnitg06UhM=";
  };

  zstdSrc = fetchzip {
    url = "https://github.com/facebook/zstd/releases/download/v1.5.7/zstd-1.5.7.tar.gz";
    hash = "sha256-tNFWIT9ydfozB8dWcmTMuZLCQmQudTFJIkSr0aG7S44=";
  };

  tracySrc = fetchzip {
    url = "https://github.com/wolfpld/tracy/archive/a64b9a20294d59421a2f57aeca3c6383d8c48169.tar.gz";
    hash = "sha256-hbNGOsGeyGSvCJ2No8RkwOib1lX2on3vNZSzyVkZdXw=";
  };

  translator = stdenvNoCC.mkDerivation {
    pname = "${pname}-translator";
    inherit version;
    src = wiicompiled;

    nativeBuildInputs = [ dotnetCorePackages.sdk_8_0 ];

    buildPhase = ''
      runHook preBuild

      export HOME="$TMPDIR/home"
      export DOTNET_CLI_TELEMETRY_OPTOUT=1
      export DOTNET_NOLOGO=1
      export DOTNET_SKIP_FIRST_TIME_EXPERIENCE=1

      mkdir -p "$HOME" "$TMPDIR/nuget-feed" "$TMPDIR/nuget-packages"
      cp ${yamldotnetNupkg} "$TMPDIR/nuget-feed/yamldotnet.15.1.2.nupkg"
      cat > "$TMPDIR/NuGet.Config" <<EOF
      <?xml version="1.0" encoding="utf-8"?>
      <configuration>
        <packageSources>
          <clear />
          <add key="local" value="$TMPDIR/nuget-feed" />
        </packageSources>
      </configuration>
      EOF

      dotnet restore translator/src/Translator.Cli/Translator.Cli.csproj \
        --configfile "$TMPDIR/NuGet.Config" \
        --packages "$TMPDIR/nuget-packages"
      dotnet build translator/src/Translator.Cli/Translator.Cli.csproj \
        -c Release \
        --no-restore \
        -p:RestorePackagesPath="$TMPDIR/nuget-packages"

      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      mkdir -p "$out"
      cp -r translator/src/Translator.Cli/bin/Release/net8.0/. "$out/"
      runHook postInstall
    '';
  };

  python = python3.withPackages (
    ps: with ps; [
      numpy
      pyopengl
      pyside6
      pyyaml
      tomlkit
    ]
  );

  clangLldStdenv = llvmPackages.stdenv.override {
    cc = llvmPackages.clang.override {
      bintools = llvmPackages.bintools;
    };
  };

  runtimeDlopenLibs = [
    alsa-lib
    dbus
    libdecor
    libdrm
    libgbm
    libglvnd
    libpulseaudio
    liburing
    libusb1
    libx11
    libxcursor
    libxext
    libxfixes
    libxi
    libxkbcommon
    libxrandr
    libxscrnsaver
    libxtst
    pipewire
    systemd
    vulkan-loader
    wayland
  ];

  runtimeLibraryPath = lib.makeLibraryPath runtimeDlopenLibs;
in
clangLldStdenv.mkDerivation {
  inherit pname version src;

  nativeBuildInputs = [
    cmake
    copyDesktopItems
    dotnetCorePackages.runtime_8_0
    makeWrapper
    ninja
    patchelf
    pkg-config
    python
    qt6.wrapQtAppsHook
    rsync
    wayland-scanner
  ];

  buildInputs = [
    abseil-cpp
    freetype
    libpng
    qt6.qtbase
    qt6.qtwayland
    vulkan-headers
    wayland-protocols
    zlib
  ]
  ++ runtimeDlopenLibs;

  dontUseCmakeConfigure = true;
  dontUseNinjaBuild = true;
  dontUseNinjaInstall = true;
  dontWrapQtApps = true;
  # Prevent fixupPhase from altering Resortcompiled after scripts/release/package.py
  # computes runtime_files SHA-256 hashes into launcher/payload/release.json.
  dontStrip = true;
  dontPatchELF = true;

  postPatch = ''
    # Drive upstream scripts/release/build.sh directly, skipping its virtualenv/PyInstaller step.
    substituteInPlace scripts/release/build.sh \
      --replace-fail \
        $'python3 -m venv .venv-launcher\n.venv-launcher/bin/python -m pip install -r launcher/requirements.txt\n.venv-launcher/bin/python scripts/release/package.py --version "$VERSION" --archive' \
        '${python}/bin/python3 scripts/release/package.py --version "$VERSION" --stage-only'

    # Respect NIX_BUILD_CORES and available RAM, and pass offline FetchContent paths.
    substituteInPlace scripts/build.sh \
      --replace-fail \
        'JOBS="$(nproc)"' \
        'JOBS="''${NIX_BUILD_CORES:-$(nproc)}"' \
      --replace-fail \
        '/MemTotal/' \
        '/MemAvailable/' \
      --replace-fail \
        '-DMKW_TRANSLATED_SHARD_MANIFEST="$TREE/generated/build_shards/shards.cmake"' \
        '-DMKW_TRANSLATED_SHARD_MANIFEST="$TREE/generated/build_shards/shards.cmake" \
    -DFETCHCONTENT_FULLY_DISCONNECTED=ON \
    -DFETCHCONTENT_SOURCE_DIR_MKW_MBEDTLS_UPSTREAM=${mbedtlsSrc} \
    -DAURORA_DAWN_PROVIDER=package \
    -DFETCHCONTENT_SOURCE_DIR_DAWN_PREBUILT=${dawnPrebuilt} \
    -DAURORA_SDL3_PROVIDER=vendor \
    -DFETCHCONTENT_SOURCE_DIR_SDL="$TMPDIR/sdl3-src" \
    -DFETCHCONTENT_SOURCE_DIR_XXHASH=${xxhashSrc} \
    -DFETCHCONTENT_SOURCE_DIR_FMT=${fmtSrc} \
    -DFETCHCONTENT_SOURCE_DIR_IMGUI=${imguiSrc} \
    -DFETCHCONTENT_SOURCE_DIR_SQLITE3=${sqlite3Src} \
    -DFETCHCONTENT_SOURCE_DIR_ZSTD=${zstdSrc} \
    -DFETCHCONTENT_SOURCE_DIR_TRACY=${tracySrc}'

    # Keep Nix store RPATHs on Resortcompiled (including dlopen'd graphics/audio/input libs),
    # and do not copy read-only Nix store libpng beside the binary.
    substituteInPlace scripts/release/package.py \
      --replace-fail \
        "if match and match[1].startswith('libpng'):" \
        "if False and match and match[1].startswith('libpng'):" \
      --replace-fail \
        "'--set-rpath', '\$ORIGIN', str(target / executable)" \
        "'--add-rpath', '\$ORIGIN:${runtimeLibraryPath}', str(target / executable)" \
      --replace-fail \
        "'--set-rpath', '\$ORIGIN', str(library)" \
        "'--add-rpath', '\$ORIGIN', str(library)"

    # Pre-populate the launcher's disc image field with the Nix-supplied dump when unset.
    substituteInPlace launcher/app.py \
      --replace-fail \
        'import json' \
        $'import json\nimport os' \
      --replace-fail \
        'self.image_path = QLineEdit(); self.image_path.setPlaceholderText("ISO, RVZ, WBFS, WIA, CISO or GCZ")' \
        'self.image_path = QLineEdit(os.environ.get("RESORTCOMPILED_DEFAULT_DUMP", "")); self.image_path.setPlaceholderText("ISO, RVZ, WBFS, WIA, CISO or GCZ")'

    # Ensure files copied out of the read-only Nix store into the user's Runtime dir are writable.
    substituteInPlace launcher/backend.py \
      --replace-fail \
        'shutil.copy2(item, target)' \
        $'shutil.copy2(item, target)\n            os.chmod(target, target.stat().st_mode | 0o200)' \
      --replace-fail \
        'shutil.copy2(item, destination)' \
        $'shutil.copy2(item, destination)\n                os.chmod(destination, destination.stat().st_mode | 0o200)'
  '';

  buildPhase = ''
    runHook preBuild

    export HOME="$TMPDIR/home"
    export DOTNET_CLI_TELEMETRY_OPTOUT=1
    mkdir -p "$HOME" external tools/bin tools/fonts

    # Stage pinned WiiCompiled tree + prebuilt translator, dtk, fonts, and writable SDL3 source.
    cp -r --no-preserve=mode ${wiicompiled} external/wiicompiled
    mkdir -p external/wiicompiled/translator/src/Translator.Cli/bin/Release/net8.0
    cp -r ${translator}/. external/wiicompiled/translator/src/Translator.Cli/bin/Release/net8.0/

    cp ${dtk} tools/bin/dtk
    chmod +x tools/bin/dtk
    cp ${fontWestern} tools/fonts/font_western.bin
    cp ${fontJapanese} tools/fonts/font_japanese.bin

    cp -r --no-preserve=mode ${sdl3Src} "$TMPDIR/sdl3-src"

    # Run upstream's full preparation, translation, native compilation, and payload staging.
    bash scripts/release/build.sh "${discImage}" "${version}"

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    app="$out/share/${pname}"
    mkdir -p "$app" "$out/bin"
    cp -a launcher "$app/launcher"
    install -Dm644 "ResortCompiled logo.png" \
      "$out/share/icons/hicolor/512x512/apps/${pname}.png"

    makeWrapper "${python}/bin/python3" "$out/bin/${pname}" \
      --add-flags "$app/launcher/app.py" \
      "''${qtWrapperArgs[@]}" \
      --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath [ libglvnd ]}" \
      --set-default RESORTCOMPILED_DEFAULT_DUMP "${discImage}"

    ln -s "$app/launcher/payload/runtime/Resortcompiled" "$out/bin/${pname}-runtime"

    runHook postInstall
  '';

  desktopItems = [
    (makeDesktopItem {
      name = pname;
      desktopName = "ResortCompiled";
      genericName = "Wii Sports Resort Native Port";
      comment = "Native PC port and launcher for Wii Sports Resort";
      exec = pname;
      icon = pname;
      categories = [ "Game" ];
    })
  ];

  meta = {
    description = "Native PC port and launcher for Wii Sports Resort via static recompilation";
    homepage = "https://github.com/redluigi323/ResortCompiled";
    license = lib.licenses.gpl3Only;
    mainProgram = pname;
    platforms = [ "x86_64-linux" ];
  };

  passthru = {
    inherit src translator discImage;
    updateScript = writeShellApplication {
      name = "update-resortcompiled";
      runtimeInputs = [ nix-update ];
      text = ''
        exec nix-update --flake --version-regex '^v([0-9]+\.[0-9]+\.[0-9]+-netplay-preview)$' resortcompiled "$@"
      '';
    };
  };
}
