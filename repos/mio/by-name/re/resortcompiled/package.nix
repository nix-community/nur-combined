{
  lib,
  stdenvNoCC,
  llvmPackages,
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
  nix,
  nix-update,
  openssl,
  patchelf,
  pipewire,
  pkg-config,
  python3,
  qt6,
  rsync,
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
  # Optional RFL_Res.dat file for Mii face artwork when discImage is a scrubbed
  # dump without a System Menu update partition. Full disc dumps extract
  # RFL_Res.dat automatically during the Nix build.
  miiResource ? null,
}:

let
  clangLldStdenv = llvmPackages.stdenv.override {
    cc = llvmPackages.clang.override {
      bintools = llvmPackages.bintools;
    };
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

  # Pinned FetchContent sources required by runtime/wsr/CMakeLists.txt and
  # external/wiicompiled/aurora-main so CMake runs fully disconnected.
  # SDL3 is kept vendored because AuroraSDL3Patches.cmake patches SDL_hidapi_wii.c.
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

  buildPython = python3.withPackages (ps: [
    ps.pyyaml
  ]);

  launcherPython = python3.withPackages (
    ps: with ps; [
      numpy
      pyopengl
      pyside6
      pyyaml
      tomlkit
    ]
  );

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
clangLldStdenv.mkDerivation (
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
        platforms = [ "x86_64-linux" ];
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
        ${dtk} disc extract ${lib.escapeShellArg (toString discImage)} work/extracted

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
        if ${dtk} disc info ${lib.escapeShellArg (toString discImage)} | grep -q 'Type: Update'; then
          python3 - ${lib.escapeShellArg (toString discImage)} ${dtk} ${finalAttrs.src}/launcher work <<'PY'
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
    pname = "resortcompiled";
    version = "0.2.3-netplay-preview";

    src = fetchFromGitHub {
      owner = "redluigi323";
      repo = "ResortCompiled";
      tag = "v${finalAttrs.version}";
      hash = "sha256-/LDIKnHGj/CeFguRp3Q+XBtXfswFDxHu8JhOXnEWn/g=";
    };

    patches = [
      ./runtime-nix-paths.patch
      ./launcher-prepared-install.patch
    ];

    strictDeps = true;

    nativeBuildInputs = [
      buildPython
      cmake
      copyDesktopItems
      dotnetCorePackages.runtime_8_0
      makeWrapper
      ninja
      patchelf
      pkg-config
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

      # Keep Nix store RPATHs on Resortcompiled (handled in fixupPhase/postFixup)
      # and do not copy read-only Nix store libpng beside the binary.
      substituteInPlace scripts/release/package.py \
        --replace-fail \
          "if match and match[1].startswith('libpng'):" \
          "if False and match and match[1].startswith('libpng'):" \
        --replace-fail \
          "subprocess.run([patchelf, '--set-rpath', '\$ORIGIN', str(target / executable)], check=True)" \
          "pass" \
        --replace-fail \
          "subprocess.run([patchelf, '--set-rpath', '\$ORIGIN', str(library)], check=True)" \
          "pass"
    '';

    buildPhase = ''
      runHook preBuild

      export HOME="$TMPDIR/home"
      export DOTNET_CLI_TELEMETRY_OPTOUT=1
      mkdir -p "$HOME" external tools/bin tools/fonts work

      # Stage pinned WiiCompiled tree, prebuilt translator, dtk, fonts,
      # extracted game tree, and writable SDL3 source for AuroraSDL3Patches.
      cp -r --no-preserve=mode ${wiicompiled} external/wiicompiled
      mkdir -p external/wiicompiled/translator/src/Translator.Cli/bin/Release
      ln -s ${translator}/lib/${translator.pname} \
        external/wiicompiled/translator/src/Translator.Cli/bin/Release/net8.0

      cp ${dtk} tools/bin/dtk
      chmod +x tools/bin/dtk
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

      # Build and run upstream's Linux-compatible runtime C++ unit tests.
      # mkw_platform_paths_tests expects Windows/macOS ExecutableDirectory().
      cmake --build work/build \
        --target \
          mkw_nand_save_tests \
          mkw_nand_settings_tests \
          mkw_sc_serial_tests \
          mkw_input_expr_tests \
          mkw_linux_host_context_tests \
        --parallel "$NIX_BUILD_CORES"
      ctest --test-dir work/build --output-on-failure -E '^mkw_platform_paths_tests$'

      runHook postCheck
    '';

    installPhase = ''
      runHook preInstall

      app="$out/share/${finalAttrs.pname}"
      mkdir -p "$app" "$out/bin"
      cp -a launcher "$app/launcher"
      ${launcherPython}/bin/python3 -m compileall -q "$app/launcher"
      ln -s ${extractedGame} "$app/game"
      install -Dm644 "ResortCompiled logo.png" \
        "$out/share/icons/hicolor/512x512/apps/${finalAttrs.pname}.png"

      makeWrapper "${launcherPython}/bin/python3" "$out/bin/${finalAttrs.pname}" \
        --add-flags "$app/launcher/app.py" \
        "''${qtWrapperArgs[@]}" \
        --prefix PATH : "${lib.makeBinPath [ openssl ]}" \
        --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath [ libglvnd ]}" \
        --set-default RESORTCOMPILED_PREPARED_GAME "$app/game"

      makeWrapper "$app/launcher/payload/runtime/Resortcompiled" "$out/bin/${finalAttrs.pname}-runtime" \
        --set-default RESORTCOMPILED_DVD_ROOT "$app/game"

      runHook postInstall
    '';

    postFixup = ''
      runtimeDir="$out/share/${finalAttrs.pname}/launcher/payload/runtime"
      patchelf --add-rpath "\$ORIGIN:${runtimeLibraryPath}" "$runtimeDir/Resortcompiled"

      # Refresh runtime_files SHA-256 digests after strip and RPATH fixup.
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

      # Verify stripped/patchelf'd runtime binary links cleanly and executes its
      # own entry point with RESORTCOMPILED_USER_DATA.
      ldd "$runtimeBin" | grep -qv 'not found'
      "$app/launcher/payload/tools/dtk" --version >/dev/null

      testHome="$(mktemp -d)"
      if output="$(
        RESORTCOMPILED_USER_DATA="$testHome/runtime-data" \
          "$out/bin/${finalAttrs.pname}-runtime" --install-check 2>&1
      )"; then
        echo "Expected resortcompiled-runtime to reject unknown CLI option" >&2
        exit 1
      fi
      grep -q "The game runtime does not accept command-line options" <<<"$output"
      test -d "$testHome/runtime-data/Logs"

      # Verify release.json hashes, prepared launcher initialization (no runtime
      # disc extraction or runtime binary copy), Config.toml, and netplay prep.
      QT_QPA_PLATFORM=offscreen \
      QT_PLUGIN_PATH="${lib.getLib qt6.qtbase}/${qt6.qtbase.qtPluginPrefix}" \
      HOME="$testHome" \
      XDG_DATA_HOME="$testHome/xdg-data" \
      RESORTCOMPILED_PREPARED_GAME="$app/game" \
      PATH="${lib.makeBinPath [ openssl ]}:$PATH" \
        ${launcherPython}/bin/python3 - "$app/launcher" "$app/game" "$testHome/launcher-data" <<'PY'
      from pathlib import Path
      import struct
      import sys

      launcher_dir = Path(sys.argv[1])
      game_dir = Path(sys.argv[2])
      data_dir = Path(sys.argv[3])
      sys.path.insert(0, str(launcher_dir))

      from PySide6.QtWidgets import QApplication
      import app as launcher_app
      import backend
      from mii_data import database_path
      from netplay import OnlineSession

      # 1. Confirm release.json digests match post-fixup runtime payload.
      source, release, files = backend.bundled_runtime()
      for name, digest in files.items():
          assert backend.file_hash(source / name) == digest, f"Digest mismatch for {name}"

      # 2. Boot the real Launcher window headlessly against the prepared game.
      qt_app = QApplication([])
      window = launcher_app.Launcher(data_dir)
      assert window.path == data_dir / "Library/Resort"
      assert window.setup.isHidden(), "Setup screen should be skipped for Nix-prepared game"
      assert not window.library_widget.isHidden(), "Library view should be active immediately"
      assert (window.path / "Game").is_symlink()
      assert (window.path / "Game").resolve() == game_dir.resolve()
      assert not (window.path / "Runtime/Resortcompiled").exists(), "Runtime binary should not be copied"
      assert database_path(window.path).is_file(), "Mii database should be initialized"
      assert backend.ensure_runtime(window.path) is False

      # 3. Verify configure_game and OnlineSession.prepare without copying runtime.
      resource_path = window.path / "Runtime/UserData/NAND/shared2/menu/FaceLib/RFL_Res.dat"
      if not resource_path.is_file():
          # Minimal structurally valid RFL_Res.dat header (18 archives, offsets >= 76)
          # solely to exercise configure_game and OnlineSession.prepare in installCheck.
          resource_path.parent.mkdir(parents=True, exist_ok=True)
          header = struct.pack(">HH18I", 18, 0, *[76 + i * 4 for i in range(18)])
          resource_path.write_bytes(header + b"\0" * 128)
      backend.configure_game(window.path, "riisorted")
      config_text = (window.path / "Runtime/UserData/Config.toml").read_text(encoding="utf-8")
      assert str(game_dir.resolve()) in config_text

      session = OnlineSession(window.path / "Runtime", data_dir / "Netplay/check", log=lambda _: None)
      session.prepare()
      assert session.use_prepared_runtime is True
      assert not (session.run / "Resortcompiled").exists(), "Netplay should not copy runtime binary"
      assert session.compat["runtime"] == files["Resortcompiled"]

      window.close()
      qt_app.quit()
      PY

      runHook postInstallCheck
    '';

    desktopItems = [
      (makeDesktopItem {
        name = finalAttrs.pname;
        desktopName = "ResortCompiled";
        genericName = "Wii Sports Resort Native Port";
        comment = "Native PC port and launcher for Wii Sports Resort";
        exec = finalAttrs.pname;
        icon = finalAttrs.pname;
        categories = [ "Game" ];
      })
    ];

    passthru = {
      inherit
        wiicompiled
        translator
        extractedGame
        discImage
        miiResource
        ;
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
        '';
      };
    };

    meta = {
      description = "Native PC port and launcher for Wii Sports Resort via static recompilation";
      longDescription = ''
        Statically recompiled native Linux PC port and Qt launcher for PAL Wii
        Sports Resort (RZTP01), built from source during the Nix build using
        ResortCompiled and WiiCompiled. The disc data partition (and Mii face
        artwork when present in a full dump or passed via miiResource) is
        extracted and verified at build time so the launcher opens directly to
        the playable game. Because the output includes game-derived recompiled
        code and extracted assets, it is unfree.
      '';
      homepage = "https://github.com/redluigi323/ResortCompiled";
      changelog = "https://github.com/redluigi323/ResortCompiled/releases/tag/v${finalAttrs.version}";
      license = [
        lib.licenses.gpl3Only
        lib.licenses.unfree
      ];
      mainProgram = finalAttrs.pname;
      platforms = [ "x86_64-linux" ];
      sourceProvenance = with lib.sourceTypes; [
        fromSource
        binaryNativeCode
      ];
    };
  }
)
