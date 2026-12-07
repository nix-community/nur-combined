{
  lib,
  stdenv,
  stdenvNoCC,
  llvmPackages,
  apple-sdk_15 ? null,
  abseil-cpp,
  alsa-lib,
  buildDotnetModule,
  cmake,
  copyDesktopItems,
  dbus,
  dotnetCorePackages,
  fetchFromGitHub,
  fetchurl,
  fetchurlAria2,
  fetchzip,
  freetype,
  git,
  libdecor,
  libdrm,
  libgbm,
  libglvnd,
  libpng,
  libpulseaudio,
  liburing,
  libusb1,
  libx11,
  libxcb,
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
  mbedtls,
  ninja,
  nix,
  nix-update,
  openssl,
  patchelf,
  pipewire,
  pkg-config,
  python3,
  qt6,
  rsync,
  rustPlatform,
  systemd,
  vulkan-headers,
  vulkan-loader,
  wayland,
  wayland-protocols,
  wayland-scanner,
  writeShellApplication,
  xxhash,
  zlib,
  zstd,
  discImage ? fetchurlAria2 {
    url = "https://archive.org/download/wii-sports-resort-eur-en-fr-de-es-it/Wii%20Sports%20Resort%20%28EUR%29%20%28En%2CFr%2CDe%2CEs%2CIt%29.wbfs";
    hash = "sha256-lEpOiMaorqCw2W/n2RHnlVypLhW5navSWBbPlyS1tPU=";
  },
  # Optional RFL_Res.dat file for Mii face artwork when discImage is a scrubbed
  # dump without a System Menu update partition. Full disc dumps extract
  # RFL_Res.dat automatically during the Nix build.
  miiResource ? null,
}:

let
  buildIsDarwin = stdenv.hostPlatform.isDarwin;
  buildIsLinux = stdenv.hostPlatform.isLinux;
  buildIsAarch64Darwin = buildIsDarwin && stdenv.hostPlatform.isAarch64;
  buildIsX86_64Linux = buildIsLinux && stdenv.hostPlatform.isx86_64;
  buildIsSupported = buildIsAarch64Darwin || buildIsX86_64Linux;

  clangLldStdenv =
    if buildIsDarwin then
      stdenv
    else
      llvmPackages.stdenv.override {
        cc = llvmPackages.clang.override {
          bintools = llvmPackages.bintools;
        };
      };

  dtk = rustPlatform.buildRustPackage {
    pname = "decomp-toolkit";
    version = dtkVersion;
    src = fetchFromGitHub {
      owner = "encounter";
      repo = "decomp-toolkit";
      tag = "v${dtkVersion}";
      hash = "sha256-5ONYYxdZcGCfDbsFcygUEBbl49vRBSQmjkhc6fUrXPM=";
    };
    cargoHash = "sha256-ahSFv1Rb7LN1PnzwIbFISq9yIXmZoVyRZD1gXxWj3jA=";
    doCheck = true;

    nativeBuildInputs = [
      git
      pkg-config
    ];
    buildInputs = [ zstd ];

    meta = {
      description = "GameCube and Wii decompilation toolkit";
      homepage = "https://github.com/encounter/decomp-toolkit";
      license = with lib.licenses; [
        asl20
        mit
      ];
      mainProgram = "dtk";
    };
  };

  # Match the Dawn commit used by the upstream prebuilt package. Dawn's own
  # CMake build expects these revision-pinned sources under third_party/.
  dawnRev = "13abc3bc8ea2d3c2050f9e77a12d012108ceee24";
  dawnSrc = fetchFromGitHub {
    owner = "google";
    repo = "dawn";
    rev = dawnRev;
    hash = "sha256-Ek7KsPJI4i27rghHABcsBgGOAOCMJAtnpuRnE+JJlj0=";
  };
  dawnEglRegistrySrc = fetchFromGitHub {
    owner = "KhronosGroup";
    repo = "EGL-Registry";
    rev = "3d7796b3721d93976b6bfe536aa97bbc4bce8667";
    hash = "sha256-csSV8Yp0p0UIrodbX5793uO5iZMjQfy+0D2wPif2+Fw=";
  };
  dawnOpenGLRegistrySrc = fetchFromGitHub {
    owner = "KhronosGroup";
    repo = "OpenGL-Registry";
    rev = "a30033d3e812c9bf10094f1010374a6b15e192eb";
    hash = "sha256-xLacUOSy783bCtv+wUnjVnNLwTQ3eLwUJtYXmELqekY=";
  };
  dawnSpirvHeadersSrc = fetchFromGitHub {
    owner = "KhronosGroup";
    repo = "SPIRV-Headers";
    rev = "1e770e7de8373a8dd49f23416cf7ca4001d01040";
    hash = "sha256-t8Shkoa90TJt1MbTOefnLaguW4eYKsRFO1Jd0AUc70Y=";
  };
  dawnSpirvToolsSrc = fetchFromGitHub {
    owner = "KhronosGroup";
    repo = "SPIRV-Tools";
    rev = "b38c4f83024546d4000b2db8e2294cf81b7f26e0";
    hash = "sha256-q5G4B75xBIXl1aG/vzbIDrc3Hs/MFoQ4nwh4ozb8hys=";
  };
  dawnVulkanHeadersSrc = fetchFromGitHub {
    owner = "KhronosGroup";
    repo = "Vulkan-Headers";
    rev = "015e25c3c91b70eb1a754d36fb14c4ba6ad9b0b9";
    hash = "sha256-pUxPwFGbOzP8ymTooeA1slFWEFsRoqUROSnndVtLiY8=";
  };
  dawnVulkanUtilityLibrariesSrc = fetchFromGitHub {
    owner = "KhronosGroup";
    repo = "Vulkan-Utility-Libraries";
    rev = "8383c46b129c2b3a5f3833e602d946d2fcc57e39";
    hash = "sha256-ZBie5uDTVEehxRQW1GZY5Ki/bnp82LoW3jfMUFL0O9A=";
  };

  version = "0.2.3-netplay-preview";
  darwinBuildArchOriginal = "[[ $(uname -m) == x86_64 ]] || { echo 'Online preview targets Linux x86-64.'; exit 1; }";
  darwinBuildArchReplacement = "case \"$(uname -s):$(uname -m)\" in Linux:x86_64|Darwin:arm64) ;; *) echo 'Online preview targets Linux x86-64 or macOS arm64.' >&2; exit 1 ;; esac";
  darwinMemInfoOriginal = "MEM_GB=$(awk '/MemTotal/{printf \"%d\", $2/1048576}' /proc/meminfo)";
  darwinMemInfoReplacement = "MEM_GB=$(( \${NIX_BUILD_CORES:-1} * 2 ))";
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

  dtkVersion = "1.9.1";

  dolphinRev = "a5e2a0d97307ef146879a6f46a86d728a3ac2e97";
  fontWestern = fetchurl {
    url = "https://raw.githubusercontent.com/dolphin-emu/dolphin/${dolphinRev}/Data/Sys/GC/font_western.bin";
    hash = "sha256-StmRvisKowXwm5Cnn8UPV4M7MLAIiQte8TNsw9nQuuA=";
  };
  fontJapanese = fetchurl {
    url = "https://raw.githubusercontent.com/dolphin-emu/dolphin/${dolphinRev}/Data/Sys/GC/font_japanese.bin";
    hash = "sha256-OPn1nVBbxOLYawGWcGGV8zrXK3/p0CnPJjByzeGdBE8=";
  };

  # Pinned FetchContent sources required by runtime/wsr/CMakeLists.txt and
  # external/wiicompiled/aurora-main so CMake runs fully disconnected.
  # SDL3 is kept vendored because AuroraSDL3Patches.cmake patches SDL_hidapi_wii.c.
  mbedtlsSrc = mbedtls.src;

  sdl3Src = fetchzip {
    url = "https://github.com/libsdl-org/SDL/releases/download/release-3.4.4/SDL3-3.4.4.tar.gz";
    hash = "sha256-jTeWYpFwYvtH7OMRlyR9KiKDFdf9plOOvMGl7Hzsi7I=";
  };

  xxhashSrc = xxhash.src;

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

  zstdSrc = zstd.src;

  tracySrc = fetchzip {
    url = "https://github.com/wolfpld/tracy/archive/a64b9a20294d59421a2f57aeca3c6383d8c48169.tar.gz";
    hash = "sha256-hbNGOsGeyGSvCJ2No8RkwOib1lX2on3vNZSzyVkZdXw=";
  };

  buildPython = python3.withPackages (ps: [
    ps.jinja2
    ps.markupsafe
    ps.pyyaml
  ]);

  dawnWebgpu = clangLldStdenv.mkDerivation {
    pname = "dawn";
    version = "0.0.0-unstable-2026-06-03";
    src = dawnSrc;

    strictDeps = true;

    nativeBuildInputs = [
      buildPython
      cmake
      ninja
      pkg-config
    ]
    ++ lib.optionals buildIsLinux [ wayland-scanner ];

    buildInputs = lib.optionals buildIsLinux [
      libx11
      libxcb
      wayland
      wayland-protocols
    ];

    cmakeFlags = [
      (lib.cmakeBool "BUILD_SHARED_LIBS" false)
      (lib.cmakeBool "DAWN_BUILD_BENCHMARKS" false)
      (lib.cmakeFeature "DAWN_BUILD_MONOLITHIC_LIBRARY" "STATIC")
      (lib.cmakeBool "DAWN_BUILD_SAMPLES" false)
      (lib.cmakeBool "DAWN_BUILD_TESTS" false)
      (lib.cmakeBool "DAWN_BUILD_PROTOBUF" false)
      (lib.cmakeBool "DAWN_ENABLE_INSTALL" true)
      (lib.cmakeBool "DAWN_FETCH_DEPENDENCIES" false)
      (lib.cmakeBool "DAWN_SUPPORTS_GLFW_FOR_WINDOWING" false)
      (lib.cmakeBool "DAWN_USE_GLFW" false)
      (lib.cmakeBool "TINT_BUILD_BENCHMARKS" false)
      (lib.cmakeBool "TINT_BUILD_CMD_TOOLS" false)
      (lib.cmakeBool "TINT_BUILD_IR_BINARY" false)
      (lib.cmakeBool "TINT_BUILD_TESTS" false)
      (lib.cmakeFeature "DAWN_ABSEIL_DIR" "${abseil-cpp.src}")
      (lib.cmakeFeature "DAWN_EGL_REGISTRY_DIR" "${dawnEglRegistrySrc}")
      (lib.cmakeFeature "DAWN_OPENGL_REGISTRY_DIR" "${dawnOpenGLRegistrySrc}")
      (lib.cmakeFeature "DAWN_SPIRV_HEADERS_DIR" "${dawnSpirvHeadersSrc}")
      (lib.cmakeFeature "DAWN_SPIRV_TOOLS_DIR" "${dawnSpirvToolsSrc}")
      (lib.cmakeFeature "DAWN_VULKAN_HEADERS_DIR" "${dawnVulkanHeadersSrc}")
      (lib.cmakeFeature "DAWN_VULKAN_UTILITY_LIBRARIES_DIR" "${dawnVulkanUtilityLibrariesSrc}")
    ]
    ++ lib.optionals buildIsLinux [ (lib.cmakeBool "DAWN_USE_WAYLAND" true) ];

    # Dawn's upstream test suite builds a separate, very large test tree. The
    # runtime's own C++ tests and install checks exercise the installed library.
    doCheck = false;
    doInstallCheck = true;

    installCheckPhase = ''
      runHook preInstallCheck
      test -f "$out/lib/libwebgpu_dawn.a"
      test -f "$out/lib/cmake/Dawn/DawnConfig.cmake"
      runHook postInstallCheck
    '';

    meta = {
      description = "Dawn WebGPU implementation for the ResortCompiled runtime";
      homepage = "https://dawn.googlesource.com/dawn";
      license = lib.licenses.bsd3;
      platforms = [
        "x86_64-linux"
        "aarch64-darwin"
      ];
    };
  };

  launcherPython = python3.withPackages (
    ps: with ps; [
      numpy
      pyopengl
      pyside6
      pyyaml
      tomlkit
    ]
  );

  runtimeDlopenLibs = lib.optionals buildIsLinux [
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

  runtimePayload = clangLldStdenv.mkDerivation (
    finalAttrs:
    let
      wiicompiled = stdenvNoCC.mkDerivation {
        pname = "${finalAttrs.pname}-wiicompiled";
        inherit (finalAttrs) version;
        src = wiicompiledSrc;

        strictDeps = true;
        dontConfigure = true;
        dontBuild = true;

        postPatch = ''
          shopt -s nullglob
          upstreamPatches=(${finalAttrs.src}/patches/wiicompiled/*.patch)
          (( ''${#upstreamPatches[@]} > 0 ))
          for p in "''${upstreamPatches[@]}"; do
            patch -p1 < "$p"
          done
          patch -p1 < ${./wiicompiled-system-dawn-threads.patch}
        '';

        installPhase = ''
          runHook preInstall
          cp -r . "$out"
          runHook postInstall
        '';
      };

      translator = buildDotnetModule {
        pname = "${finalAttrs.pname}-translator";
        inherit (finalAttrs) version;
        src = wiicompiled;

        projectFile = "translator/src/Translator.Cli/Translator.Cli.csproj";
        nugetDeps = ./translator-deps.json;
        dotnet-sdk = dotnetCorePackages.sdk_8_0;
        dotnet-runtime = dotnetCorePackages.runtime_8_0;
        executables = [ "Translator.Cli" ];

        meta = {
          description = "PowerPC to C++ static translator for ResortCompiled";
          homepage = "https://github.com/patchzyy/wiicompiled";
          license = lib.licenses.gpl3Only;
          mainProgram = "Translator.Cli";
          platforms = [
            "x86_64-linux"
            "aarch64-darwin"
          ];
        };
      };

      # Extract and verify the Wii Sports Resort disc data partition during the
      # Nix build so the runtime and launcher read it directly from the Nix store
      # without extracting or duplicating the disc image at runtime.
      extractedGame = stdenvNoCC.mkDerivation {
        pname = "${finalAttrs.pname}-game";
        inherit (finalAttrs) version;

        strictDeps = true;
        dontUnpack = true;
        dontConfigure = true;

        nativeBuildInputs = [
          buildPython
        ];

        buildPhase = ''
          runHook preBuild

          mkdir -p work/extracted
          ${dtk}/bin/dtk disc extract ${lib.escapeShellArg (toString discImage)} work/extracted

          python3 - work/extracted ${finalAttrs.src}/projects/wsr/recomp.yml <<'PY'
          import hashlib
          from pathlib import Path
          import sys
          import yaml

          extracted = Path(sys.argv[1])
          manifest = yaml.safe_load(Path(sys.argv[2]).read_text(encoding="utf-8"))
          boot = extracted / "sys/boot.bin"
          dol = extracted / "sys/main.dol"
          if not boot.is_file() or not dol.is_file() or not (extracted / "files").is_dir():
              raise SystemExit("Extracted disc image is missing sys/boot.bin, sys/main.dol, or files/.")
          game_id = boot.read_bytes()[:6]
          if game_id != b"RZTP01":
              raise SystemExit(f"Expected PAL Wii Sports Resort (RZTP01), got {game_id!r}.")
          with dol.open("rb") as stream:
              digest = hashlib.file_digest(stream, "sha256").hexdigest()
          expected = manifest["inputs"]["dol"]["sha256"]
          if digest != expected:
              raise SystemExit(f"main.dol SHA-256 mismatch: got {digest}, expected {expected}.")
          PY
        ''
        + lib.optionalString (miiResource != null) ''
          python3 - ${lib.escapeShellArg (toString miiResource)} ${finalAttrs.src}/launcher work/RFL_Res.dat <<'PY'
          from pathlib import Path
          import sys

          sys.path.insert(0, sys.argv[2])
          from mii_resources import validate_resource

          data = Path(sys.argv[1]).read_bytes()
          validate_resource(data)
          Path(sys.argv[3]).write_bytes(data)
          PY
        ''
        + lib.optionalString (miiResource == null) ''
          if ${dtk}/bin/dtk disc info ${lib.escapeShellArg (toString discImage)} | grep -q 'Type: Update'; then
            python3 - ${lib.escapeShellArg (toString discImage)} ${dtk}/bin/dtk ${finalAttrs.src}/launcher work <<'PY'
          from pathlib import Path
          import shutil
          import subprocess
          import sys

          sys.path.insert(0, sys.argv[3])
          from mii_resources import recover_resource

          work = Path(sys.argv[4])
          stage = work / "mii-stage"
          stage.mkdir(parents=True, exist_ok=True)
          recover_resource(
              Path(sys.argv[1]),
              stage,
              Path(sys.argv[2]),
              lambda args: subprocess.run(args, check=True),
              lambda: None,
          )
          shutil.copy2(
              stage / "Runtime/UserData/NAND/shared2/menu/FaceLib/RFL_Res.dat",
              work / "RFL_Res.dat",
          )
          PY
          fi
        ''
        + ''
          runHook postBuild
        '';

        installPhase = ''
          runHook preInstall

          mkdir -p "$out"
          cp -a work/extracted/. "$out/"
        ''
        + (
          if miiResource != null then
            ''
              install -Dm644 work/RFL_Res.dat "$out/RFL_Res.dat"
            ''
          else
            ''
              if [ -f work/RFL_Res.dat ]; then
                install -Dm644 work/RFL_Res.dat "$out/RFL_Res.dat"
              fi
            ''
        )
        + ''
          runHook postInstall
        '';
      };
    in
    {
      pname = "resortcompiled-runtime";
      inherit version src;

      patches = [
        ./runtime-nix-paths.patch
      ]
      ++ lib.optionals buildIsDarwin [ ./input-expr-timing-test.patch ];

      strictDeps = true;

      nativeBuildInputs = [
        buildPython
        cmake
        copyDesktopItems
        dotnetCorePackages.runtime_8_0
        makeWrapper
        ninja
        pkg-config
        qt6.wrapQtAppsHook
        rsync
      ]
      ++ lib.optionals buildIsLinux [
        patchelf
        wayland-scanner
      ];

      buildInputs = [
        abseil-cpp
        dawnWebgpu
        freetype
        libpng
        qt6.qtbase
        zlib
      ]
      ++ lib.optionals buildIsLinux [
        qt6.qtwayland
        vulkan-headers
        wayland-protocols
      ]
      # Dawn's Metal backend links against APIs added after the default
      # nixpkgs macOS 14 SDK.
      ++ lib.optionals buildIsDarwin [ apple-sdk_15 ]
      ++ runtimeDlopenLibs;

      dontUseCmakeConfigure = true;
      dontUseNinjaBuild = true;
      dontUseNinjaInstall = true;
      dontWrapQtApps = true;

      postPatch = ''
        patchShebangs --build scripts

        # Drive upstream scripts/release/build.sh directly, reusing the
        # pre-extracted disc derivation and skipping the virtualenv/PyInstaller step.
        substituteInPlace scripts/release/build.sh \
          --replace-fail \
            'bash scripts/extract.sh "$IMAGE"' \
            ': # work/extracted is staged from the Nix-prepared game derivation' \
          --replace-fail \
            $'python3 -m venv .venv-launcher\n.venv-launcher/bin/python -m pip install -r launcher/requirements.txt\n.venv-launcher/bin/python scripts/release/package.py --version "$VERSION" --archive' \
            '${buildPython}/bin/python3 scripts/release/package.py --version "$VERSION" --stage-only'

        # Respect NIX_BUILD_CORES and available RAM, and pass offline FetchContent paths.
        substituteInPlace scripts/build.sh \
          --replace-fail \
            'JOBS="$(nproc)"' \
            'JOBS="''${NIX_BUILD_CORES:-$(nproc)}"' \
          --replace-fail \
            '-DMKW_TRANSLATED_SHARD_MANIFEST="$TREE/generated/build_shards/shards.cmake"' \
            '-DMKW_TRANSLATED_SHARD_MANIFEST="$TREE/generated/build_shards/shards.cmake" \
        -DFETCHCONTENT_FULLY_DISCONNECTED=ON \
        -DFETCHCONTENT_SOURCE_DIR_MKW_MBEDTLS_UPSTREAM=${mbedtlsSrc} \
        -DAURORA_DAWN_PROVIDER=system \
        -DDawn_DIR=${dawnWebgpu}/lib/cmake/Dawn \
        -DAURORA_SDL3_PROVIDER=vendor \
        -DFETCHCONTENT_SOURCE_DIR_SDL="$TMPDIR/sdl3-src" \
        -DFETCHCONTENT_SOURCE_DIR_XXHASH=${xxhashSrc} \
        -DFETCHCONTENT_SOURCE_DIR_FMT=${fmtSrc} \
        -DFETCHCONTENT_SOURCE_DIR_IMGUI=${imguiSrc} \
        -DFETCHCONTENT_SOURCE_DIR_SQLITE3=${sqlite3Src} \
        -DFETCHCONTENT_SOURCE_DIR_ZSTD=${zstdSrc} \
        -DFETCHCONTENT_SOURCE_DIR_TRACY=${tracySrc}'

        # Keep Nix store RPATHs on Resortcompiled (handled in fixupPhase/postFixup)
        # and do not copy read-only Nix store libpng beside the binary.
        substituteInPlace scripts/release/package.py \
        --replace-fail \
          'for pattern in ("*.dll", "*.so", "*.so.*"):' \
          'for pattern in ("*.dll", "*.so", "*.so.*", "*.dylib"):' \
          --replace-fail \
            "if match and match[1].startswith('libpng'):" \
            "if False and match and match[1].startswith('libpng'):" \
          --replace-fail \
            "subprocess.run([patchelf, '--set-rpath', '\$ORIGIN', str(target / executable)], check=True)" \
            "pass" \
          --replace-fail \
            "subprocess.run([patchelf, '--set-rpath', '\$ORIGIN', str(library)], check=True)" \
            "pass"

        ${lib.optionalString buildIsLinux ''
          substituteInPlace scripts/build.sh \
            --replace-fail '/MemTotal/' '/MemAvailable/'
        ''}
        ${lib.optionalString buildIsDarwin ''
          substituteInPlace scripts/build.sh \
            --replace-fail \
              '-DCMAKE_EXE_LINKER_FLAGS="-fuse-ld=lld"' \
              '-DCMAKE_EXE_LINKER_FLAGS=""' \
            --replace-fail ${lib.escapeShellArg darwinMemInfoOriginal} \
              ${lib.escapeShellArg darwinMemInfoReplacement}

          substituteInPlace scripts/release/build.sh \
            --replace-fail ${lib.escapeShellArg darwinBuildArchOriginal} \
              ${lib.escapeShellArg darwinBuildArchReplacement}

          substituteInPlace scripts/release/package.py \
            --replace-fail ${lib.escapeShellArg "if sys.platform not in (\"linux\", \"win32\"):"} \
              ${lib.escapeShellArg "if sys.platform not in (\"linux\", \"win32\", \"darwin\"):"}
        ''}
      '';

      buildPhase = ''
        runHook preBuild

        export HOME="$TMPDIR/home"
        export DOTNET_CLI_TELEMETRY_OPTOUT=1
        mkdir -p "$HOME" external tools/bin tools/fonts work

        # Stage pinned WiiCompiled tree, built translator, source-built dtk, fonts,
        # extracted game tree, and writable SDL3 source for AuroraSDL3Patches.
        cp -r --no-preserve=mode ${wiicompiled} external/wiicompiled
        mkdir -p external/wiicompiled/translator/src/Translator.Cli/bin/Release
        ln -s ${translator}/lib/${translator.pname} \
          external/wiicompiled/translator/src/Translator.Cli/bin/Release/net8.0

        install -Dm755 ${dtk}/bin/dtk tools/bin/dtk
        cp ${fontWestern} tools/fonts/font_western.bin
        cp ${fontJapanese} tools/fonts/font_japanese.bin

        ln -s ${extractedGame} work/extracted
        cp -r --no-preserve=mode ${sdl3Src} "$TMPDIR/sdl3-src"

        # Run upstream's project configuration, translation, native compilation,
        # and payload staging.
        bash scripts/release/build.sh "${extractedGame}" "${finalAttrs.version}"

        runHook postBuild
      '';

      doCheck = true;
      checkPhase = ''
        runHook preCheck

        # Build and run upstream's runtime C++ unit tests.
        # mkw_platform_paths_tests expects Windows/macOS ExecutableDirectory().
        testTargets=(
          mkw_nand_save_tests
          mkw_nand_settings_tests
          mkw_sc_serial_tests
          mkw_input_expr_tests
        )
        ${lib.optionalString buildIsLinux ''
          testTargets+=(mkw_linux_host_context_tests)
        ''}
        ${lib.optionalString buildIsDarwin ''
          testTargets+=(
            mkw_macos_context_abi_tests
            mkw_macos_host_context_tests
            mkw_macos_guest_flat_memory_tests
          )
        ''}
        cmake --build work/build --target "''${testTargets[@]}" --parallel "$NIX_BUILD_CORES"
        ctest --test-dir work/build --output-on-failure -E '^mkw_platform_paths_tests$'

        runHook postCheck
      '';

      installPhase = ''
        runHook preInstall

        app="$out/share/${finalAttrs.pname}"
        mkdir -p "$app"
        cp -a launcher "$app/launcher"

        runHook postInstall
      '';

      postFixup = ''
        runtimeDir="$out/share/${finalAttrs.pname}/launcher/payload/runtime"
        ${lib.optionalString buildIsLinux ''
          patchelf --add-rpath "\$ORIGIN:${runtimeLibraryPath}" "$runtimeDir/Resortcompiled"
        ''}

        # Refresh runtime_files SHA-256 digests after strip and binary fixup.
        ${buildPython}/bin/python3 - "$out/share/${finalAttrs.pname}/launcher/payload" <<'PY'
        import hashlib
        import json
        from pathlib import Path
        import sys

        payload = Path(sys.argv[1])
        runtime = payload / "runtime"
        manifest_path = payload / "release.json"
        manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
        manifest["runtime_files"] = {
            p.relative_to(runtime).as_posix(): hashlib.sha256(p.read_bytes()).hexdigest()
            for p in sorted(runtime.rglob("*"))
            if p.is_file()
        }
        manifest_path.write_text(json.dumps(manifest, indent=2), encoding="utf-8")
        PY
      '';

      doInstallCheck = true;
      installCheckPhase = ''
        runHook preInstallCheck

        app="$out/share/${finalAttrs.pname}"
        runtimeBin="$app/launcher/payload/runtime/Resortcompiled"

        # Verify the runtime binary links cleanly and executes its own entry
        # point with RESORTCOMPILED_USER_DATA.
        ${lib.optionalString buildIsLinux ''
          ldd "$runtimeBin" | grep -qv 'not found'
        ''}
        "$app/launcher/payload/tools/dtk" --version >/dev/null

        testHome="$(mktemp -d)"
        if output="$(
          RESORTCOMPILED_USER_DATA="$testHome/runtime-data" \
            "$runtimeBin" --install-check 2>&1
        )"; then
          echo "Expected resortcompiled-runtime to reject unknown CLI option" >&2
          exit 1
        fi
        grep -q "The game runtime does not accept command-line options" <<<"$output"
        test -d "$testHome/runtime-data/Logs"

        runHook postInstallCheck
      '';

      passthru = {
        inherit
          wiicompiled
          translator
          extractedGame
          dtk
          dawnWebgpu
          ;
      };
    }
  );

  updateScript = writeShellApplication {
    name = "update-resortcompiled";
    runtimeInputs = [
      nix
      nix-update
      python3
    ];
    text = ''
      nix-update --flake --version-regex '^v([0-9]+\.[0-9]+\.[0-9]+(-[A-Za-z0-9.-]+)?)$' resortcompiled "$@"

      # Keep the coupled WiiCompiled commit and hash in sync with upstream setup.sh.
      src_path="$(nix build --no-link --print-out-paths .#resortcompiled.src)"
      pkg_file="by-name/re/resortcompiled/package.nix"
      upstream_rev="$(
        python3 - "$src_path/setup.sh" <<'PY'
      import re, sys
      text = open(sys.argv[1], encoding="utf-8").read()
      match = re.search(r'WIICOMPILED_REF="\$\{WIICOMPILED_REF:-([0-9a-f]{40})\}"', text)
      if not match:
          raise SystemExit("Could not find WIICOMPILED_REF in upstream setup.sh")
      print(match.group(1))
      PY
      )"
      current_rev="$(
        python3 - "$pkg_file" <<'PY'
      import re, sys
      text = open(sys.argv[1], encoding="utf-8").read()
      match = re.search(r'wiicompiledRev = "([0-9a-f]{40})";', text)
      if not match:
          raise SystemExit("Could not find wiicompiledRev in package.nix")
      print(match.group(1))
      PY
      )"
      if [ "$upstream_rev" != "$current_rev" ]; then
        new_hash="$(
          nix-prefetch-url --unpack --type sha256 \
            "https://github.com/patchzyy/wiicompiled/archive/$upstream_rev.tar.gz"
        )"
        new_sri="$(nix hash convert --hash-algo sha256 --to sri "$new_hash")"
        python3 - "$pkg_file" "$current_rev" "$upstream_rev" "$new_sri" <<'PY'
      from pathlib import Path
      import re, sys

      pkg_path, old_rev, new_rev, new_sri = sys.argv[1:]
      text = Path(pkg_path).read_text(encoding="utf-8")
      updated, count = re.subn(
          rf'(wiicompiledRev = "){re.escape(old_rev)}(";[\s\S]*?wiicompiledSrc = fetchFromGitHub \{{[\s\S]*?hash = ")sha256-[^"]+(")',
          rf'\g<1>{new_rev}\g<2>{new_sri}\g<3>',
          text,
          count=1,
      )
      if count != 1:
          raise SystemExit("Failed to update wiicompiledRev and wiicompiledSrc.hash")
      Path(pkg_path).write_text(updated, encoding="utf-8")
      PY
      fi

      # Aurora's Dawn package version maps to a Google Dawn revision. Keep the
      # Dawn source and its DEPS-pinned Khronos sources in sync with it.
      wiicompiled_path="$(nix build --no-link --print-out-paths .#resortcompiled.runtimePayload.wiicompiled)"
      python3 ${./update-dawn-pins.py} "$pkg_file" "$wiicompiled_path"
    '';
  };

  mkLauncher =
    { pname, prepareGame }:
    stdenvNoCC.mkDerivation (finalAttrs: {
      inherit pname version src;

      strictDeps = true;
      patches =
        lib.optionals prepareGame [
          ./launcher-prepared-install.patch
          ./launcher-hardcoded-dump.patch
        ]
        ++ lib.optionals (!prepareGame) [ ./launcher-nix-writable.patch ];

      nativeBuildInputs = [
        buildPython
        makeWrapper
        qt6.wrapQtAppsHook
      ]
      ++ lib.optionals buildIsLinux [ copyDesktopItems ];

      buildInputs = [
        qt6.qtbase
      ]
      ++ lib.optionals buildIsLinux [ qt6.qtwayland ]
      ++ lib.optionals buildIsDarwin [ apple-sdk_15 ];

      dontConfigure = true;
      dontBuild = true;
      dontWrapQtApps = true;

      installPhase = ''
        runHook preInstall

        app="$out/share/${finalAttrs.pname}"
        mkdir -p "$app" "$out/bin"
        cp -a launcher "$app/launcher"
        # The separate runtime derivation hashes the payload after ELF fixup.
        ln -s ${runtimePayload}/share/resortcompiled-runtime/launcher/payload "$app/launcher/payload"
        ${launcherPython}/bin/python3 -m compileall -q "$app/launcher"
        ${lib.optionalString prepareGame ''
          ln -s ${runtimePayload.passthru.extractedGame} "$app/game"
        ''}
        install -Dm644 "ResortCompiled logo.png" \
          "$out/share/icons/hicolor/512x512/apps/${finalAttrs.pname}.png"

        wrapArgs=(
          --add-flags "$app/launcher/app.py"
          "''${qtWrapperArgs[@]}"
          --prefix PATH : "${lib.makeBinPath [ openssl ]}"
        )
        ${lib.optionalString buildIsLinux ''
          wrapArgs+=(--prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath [ libglvnd ]}")
        ''}
        ${lib.optionalString prepareGame ''
          wrapArgs+=(--set-default RESORTCOMPILED_PREPARED_GAME "$app/game")
        ''}
        makeWrapper "${launcherPython}/bin/python3" "$out/bin/${finalAttrs.pname}" "''${wrapArgs[@]}"

        ${lib.optionalString prepareGame ''
          makeWrapper "$app/launcher/payload/runtime/Resortcompiled" "$out/bin/${finalAttrs.pname}-runtime" \
            --set-default RESORTCOMPILED_DVD_ROOT "$app/game"
        ''}

        runHook postInstall
      '';

      doInstallCheck = true;
      installCheckPhase = ''
        runHook preInstallCheck
        testHome="$(mktemp -d)"
      ''
      + (
        if prepareGame then
          ''
            QT_QPA_PLATFORM=offscreen \
            QT_PLUGIN_PATH="${lib.getLib qt6.qtbase}/${qt6.qtbase.qtPluginPrefix}" \
            HOME="$testHome" \
            XDG_DATA_HOME="$testHome/xdg-data" \
            RESORTCOMPILED_PREPARED_GAME="$out/share/${finalAttrs.pname}/game" \
            PATH="${lib.makeBinPath [ openssl ]}:$PATH" \
              ${launcherPython}/bin/python3 - "$out/share/${finalAttrs.pname}/launcher" \
                "$out/share/${finalAttrs.pname}/game" "$testHome/launcher-data" <<'PY'
            from pathlib import Path
            import struct
            import sys

            launcher_dir = Path(sys.argv[1])
            game_dir = Path(sys.argv[2])
            data_dir = Path(sys.argv[3])
            sys.path.insert(0, str(launcher_dir))

            from PySide6.QtWidgets import QApplication, QLabel, QPushButton
            import app as launcher_app
            import backend
            from mii_data import database_path
            from netplay import OnlineSession

            source, _, files = backend.bundled_runtime()
            for name, digest in files.items():
                assert backend.file_hash(source / name) == digest, f"Digest mismatch for {name}"

            qt_app = QApplication([])
            window = launcher_app.Launcher(data_dir)
            assert window.path == data_dir / "Library/Resort"
            # Riisorted (the enhanced edition) is the launcher's default edition.
            assert window.edition == "riisorted"
            assert window.editions["riisorted"].isChecked()
            assert not window.editions["original"].isChecked()
            assert window.play_button.text() == "Play Riisorted"
            assert not window.online_button.isHidden()
            assert not hasattr(window, "setup")
            assert not hasattr(window, "artwork_notice")
            assert not hasattr(window, "artwork_button")
            assert not window.library_widget.isHidden()
            assert (window.path / "Game").is_symlink()
            assert (window.path / "Game").resolve() == game_dir.resolve()
            assert not (window.path / "Runtime/Resortcompiled").exists()
            assert database_path(window.path).is_file()
            assert window.play_button.isEnabled()

            texts = {
                control.text()
                for kind in (QLabel, QPushButton)
                for control in window.findChildren(kind)
            }
            assert not any("face artwork still needs setup" in text for text in texts)
            assert not any(text in {
                "Choose disc…", "Browse…", "Install Wii Sports Resort",
                "Set up face artwork…", "Locate installation",
            } for text in texts)

            # The fixed dump may be scrubbed, so gameplay must not depend on a
            # user-facing complete-disc workflow.
            backend.configure_game(window.path, "original")
            assert backend.ensure_runtime(window.path) is False

            resource_path = window.path / "Runtime/UserData/NAND/shared2/menu/FaceLib/RFL_Res.dat"
            if not resource_path.is_file():
                resource_path.parent.mkdir(parents=True, exist_ok=True)
                header = struct.pack(">HH18I", 18, 0, *[76 + i * 4 for i in range(18)])
                resource_path.write_bytes(header + b"\0" * 128)
            backend.configure_game(window.path, "riisorted")
            config_text = (window.path / "Runtime/UserData/Config.toml").read_text(encoding="utf-8")
            assert str(game_dir.resolve()) in config_text

            if sys.platform == "linux":
                session = OnlineSession(window.path / "Runtime", data_dir / "Netplay/check", log=lambda _: None)
                session.prepare()
                assert session.use_prepared_runtime is True
                assert not (session.run / "Resortcompiled").exists()
                assert session.compat["runtime"] == files["Resortcompiled"]

            window.close()
            qt_app.quit()
            PY
          ''
        else
          ''
            env -u RESORTCOMPILED_PREPARED_GAME \
            QT_QPA_PLATFORM=offscreen \
            QT_PLUGIN_PATH="${lib.getLib qt6.qtbase}/${qt6.qtbase.qtPluginPrefix}" \
            HOME="$testHome" \
            XDG_DATA_HOME="$testHome/xdg-data" \
            PATH="${lib.makeBinPath [ openssl ]}:$PATH" \
              ${launcherPython}/bin/python3 - "$out/share/${finalAttrs.pname}/launcher" \
                  "${runtimePayload.passthru.extractedGame}" "$testHome/launcher-data" <<'PY'
            from pathlib import Path
            import json
            import os
            import stat
            import sys

            launcher_dir = Path(sys.argv[1])
            game_dir = Path(sys.argv[2])
            data_dir = Path(sys.argv[3])
            sys.path.insert(0, str(launcher_dir))

            from PySide6.QtWidgets import QApplication
            import app as launcher_app
            import backend

            assert "RESORTCOMPILED_PREPARED_GAME" not in os.environ
            qt_app = QApplication([])
            window = launcher_app.Launcher(data_dir)
            assert window.path is None
            assert not window.setup.isHidden()
            assert window.image_path.text() == ""
            assert window.library_path.text() == str(data_dir / "Library")

            root = data_dir / "Library/Resort"
            root.mkdir(parents=True)
            (root / "Game").symlink_to(game_dir)
            backend.atomic_text(root / "installation.json", json.dumps({
                "schema": 1,
                "application": backend.APP_ID,
                "game_id": backend.GAME_ID,
                "dol_sha256": backend.DOL_SHA256,
                "release": "install-check",
                "installed_at": 0,
            }))
            backend.ensure_runtime(root)
            runtime = root / "Runtime" / backend.game_executable()
            assert runtime.is_file()
            assert runtime.stat().st_mode & stat.S_IWUSR

            window.close()
            qt_app.quit()
            PY
          ''
      )
      + ''
        runHook postInstallCheck
      '';

      desktopItems = [
        (makeDesktopItem {
          name = finalAttrs.pname;
          desktopName = if prepareGame then "ResortCompiled" else "ResortCompiled Launcher";
          genericName = "Wii Sports Resort Native Port";
          comment =
            if prepareGame then
              "Native PC port and launcher for Wii Sports Resort"
            else
              "Upstream launcher for native Wii Sports Resort installations";
          exec = finalAttrs.pname;
          icon = finalAttrs.pname;
          categories = [ "Game" ];
        })
      ];

      passthru = {
        inherit
          runtimePayload
          discImage
          miiResource
          updateScript
          ;
        extractedGame = runtimePayload.passthru.extractedGame;
      };

      meta = {
        description =
          if prepareGame then
            "Native PC port and launcher for Wii Sports Resort via static recompilation"
          else
            "Upstream ResortCompiled launcher built from source";
        longDescription =
          if prepareGame then
            ''
              Statically recompiled native Linux and Apple Silicon macOS PC port and
              Qt launcher for PAL Wii Sports Resort (RZTP01), built from source using
              ResortCompiled and WiiCompiled. The game data comes from the dump configured
              by the package arguments; the launcher opens directly to the playable game
              with the Riisorted (enhanced) edition selected by default.
              Because the output includes game-derived recompiled code and extracted
              assets, it is unfree.
            ''
          else
            ''
              The upstream Qt release launcher for PAL Wii Sports Resort (RZTP01) on Linux
              and Apple Silicon macOS, packaged without a dump argument. It carries the
              source-built native runtime but asks for a matching user-provided disc on first run.
              Because the runtime contains game-derived recompiled code, it is unfree.
            '';
        homepage = "https://github.com/redluigi323/ResortCompiled";
        changelog = "https://github.com/redluigi323/ResortCompiled/releases/tag/v${finalAttrs.version}";
        license = [
          lib.licenses.gpl3Only
          lib.licenses.unfree
        ];
        mainProgram = finalAttrs.pname;
        platforms = [
          "x86_64-linux"
          "aarch64-darwin"
        ];
        sourceProvenance = with lib.sourceTypes; [ fromSource ];
      };
    });

  prepared = mkLauncher {
    pname = "resortcompiled";
    prepareGame = true;
  };

  upstreamLauncher = mkLauncher {
    pname = "resortcompiled-launcher";
    prepareGame = false;
  };
in
assert buildIsSupported;
prepared
// {
  passthru = prepared.passthru // {
    inherit upstreamLauncher;
  };
}
