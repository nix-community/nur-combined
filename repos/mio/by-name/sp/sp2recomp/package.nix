{
  lib,
  stdenv,
  alsa-lib,
  cmake,
  coreutils,
  curl,
  dejavu_fonts,
  fetchFromGitHub,
  fetchurl,
  fetchzip,
  file,
  gnused,
  jq,
  moltenvk,
  nix,
  nix-update,
  ninja,
  nstool,
  python3,
  libpulseaudio,
  python3Packages,
  sp2,
  spirv-tools,
  sdl3,
  unzip,
  vulkan-headers,
  vulkan-loader,
  dotnetCorePackages,
  writeShellApplication,
  gameDump ? sp2,
  baseGame ? "${gameDump}/Splatoon 2 [0100F8F0000A2000][v0] (3.12 GB).nsz",
  updateGame ? "${gameDump}/Splatoon 2 [0100F8F0000A2800][v3342336] (2.97 GB).nsz",
  keys ? fetchFromGitHub {
    owner = "AfterHrs";
    repo = "prodkeys";
    rev = "2992bc31895df705cccd57d820d76527b33a4b8a";
    hash = "sha256-z84ckiBKTNSofs9FbUfRVKNWeEnvFg/yhboeTpVgs+4=";
  },
}:

let
  version = "1.0.5";
  buildIsDarwin = stdenv.buildPlatform.isDarwin;
  buildIsLinux = stdenv.buildPlatform.isLinux;
  platformFile = if buildIsDarwin then "platform_mac.cpp" else "platform_linux.cpp";
  vkIcdLine = lib.optionalString buildIsDarwin (
    "export VK_ICD_FILENAMES='${moltenvk}/share/vulkan/icd.d/MoltenVK_icd.json'; export VK_DRIVER_FILES=\"$VK_ICD_FILENAMES\""
  );
  llvmMingwVersion = 20261202;
  llvmMingwDarwinHash = "sha256-2JdwyAmtJ05nohOCjPPXhg8dSCwjjmCIZSXYLhE0eA0=";
  releaseArchive = fetchurl {
    url = "https://github.com/bangmcpe3321/sp2recomp/releases/download/v${version}/sp2recomp-v${version}-Windows-x64.zip";
    hash = "sha256-fefnxFZ60p6WfVy1pfOqMXdAj/KaRDO/XLiy9bQzs7k=";
  };

  pythonEnv = python3.withPackages (packages: [
    packages.capstone
    packages.lz4
  ]);

  nsz = python3Packages.nsz.override { withGUI = false; };

  src = fetchFromGitHub {
    owner = "bangmcpe3321";
    repo = "sp2recomp";
    tag = "v${version}";
    hash = "sha256-/xyCZ1CpIdE9NhSb2kq596W90JHZnk5YN97hPwuErw4=";
  };

  llvmMingw =
    assert lib.assertMsg (
      stdenv.buildPlatform.isDarwin || stdenv.buildPlatform.system == "x86_64-linux"
    ) "sp2recomp supports x86_64 Linux and Darwin builders";
    fetchzip {
      url =
        if stdenv.buildPlatform.isDarwin then
          "https://github.com/mstorsjo/llvm-mingw/releases/download/${toString llvmMingwVersion}/llvm-mingw-${toString llvmMingwVersion}-ucrt-macos-universal.tar.xz"
        else
          "https://github.com/mstorsjo/llvm-mingw/releases/download/${toString llvmMingwVersion}/llvm-mingw-${toString llvmMingwVersion}-ucrt-ubuntu-22.04-x86_64.tar.xz";
      hash =
        if stdenv.buildPlatform.isDarwin then
          llvmMingwDarwinHash
        else
          "sha256-2IJZQLuWDLJTMAcXKt75R5jBMKOE/5s7a0aob9q4uoc=";
    };

  gameData = stdenv.mkDerivation {
    pname = "sp2recomp-game-data";
    inherit version;

    nativeBuildInputs = [
      pythonEnv
      nsz
      nstool
    ];

    dontConfigure = true;
    dontUnpack = true;

    buildPhase = ''
      runHook preBuild

      export HOME="$TMPDIR/home"
      mkdir -p "$HOME/.switch"

      keys_dir=${keys}
      if [ -f "$keys_dir/prod.keys" ]; then
        sed -e '/^[[:space:]]*#/d' -e 's/[[:space:]]+#.*$/ /' \
          "$keys_dir/prod.keys" > "$TMPDIR/prod.keys"
        if [ -f "$keys_dir/title.keys" ]; then
          cp "$keys_dir/title.keys" "$HOME/.switch/title.keys"
          cp "$keys_dir/title.keys" "$TMPDIR/title.keys"
        else
          touch "$HOME/.switch/title.keys"
          touch "$TMPDIR/title.keys"
        fi
      else
        sed -e '/^[[:space:]]*#/d' -e 's/[[:space:]]+#.*$/ /' \
          "$keys_dir" > "$TMPDIR/prod.keys"
        touch "$HOME/.switch/title.keys"
        touch "$TMPDIR/title.keys"
      fi
      test -s "$TMPDIR/prod.keys"

      ${pythonEnv}/bin/python ${./extract-dump.py} \
        --base "${baseGame}" \
        --update "${updateGame}" \
        --keys "$TMPDIR/prod.keys" \
        --title-keys "$TMPDIR/title.keys" \
        --out "$PWD/game"

      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      mkdir -p "$out"
      cp -a game/extract "$out/extract"
      cp game/dump.json "$out/dump.json"
      runHook postInstall
    '';
  };

  generated = stdenv.mkDerivation {
    pname = "sp2recomp-generated";
    inherit version;

    nativeBuildInputs = [ pythonEnv ];

    dontConfigure = true;
    dontUnpack = true;

    buildPhase = ''
      runHook preBuild

      cp -r ${src}/v552 "$PWD/v552"
      chmod -R u+w "$PWD/v552"
      substituteInPlace "$PWD/v552/patch_resolution.py" \
        --replace-fail \
          "/mnt/d/nintendo/hactool-1.4.0-win/s2_update_v552/exefs/main" \
          "${gameData}/extract/exefs/main" \
        --replace-fail \
          "/mnt/c/sp2stage/sp2-v552-dev/private/analysis/main.bin" \
          "$PWD/private/analysis/main.bin"

      mkdir -p "$PWD/private"
      cd "$PWD/v552"
      export SP2_V552_EXEFS="${gameData}/extract/exefs"
      export SP2_V552_DATA="$OLDPWD/private"
      ${pythonEnv}/bin/python generate.py

      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      mkdir -p "$out"
      cp -a gen "$out/gen"
      cp -a "$OLDPWD/private/analysis" "$out/analysis"
      cp "$OLDPWD/modules.json" "$out/modules.json"
      runHook postInstall
    '';
  };

  windowsCompiled = stdenv.mkDerivation {
    pname = "sp2recomp-executable";
    inherit version;

    nativeBuildInputs = [ pythonEnv ];

    dontConfigure = true;
    dontUnpack = true;
    enableParallelBuilding = true;

    buildPhase = ''
      runHook preBuild

      export HOME="$TMPDIR/home"
      mkdir -p "$HOME/vkheaders"
      ln -s ${llvmMingw} "$HOME/llvm-mingw"
      ln -s ${vulkan-headers}/include "$HOME/vkheaders/include"

      cp -r ${src}/v552 "$PWD/v552"
      chmod -R u+w "$PWD/v552"
      substituteInPlace "$PWD/v552/patch_resolution.py" \
        --replace-fail \
          "/mnt/d/nintendo/hactool-1.4.0-win/s2_update_v552/exefs/main" \
          "${gameData}/extract/exefs/main" \
        --replace-fail \
          "/mnt/c/sp2stage/sp2-v552-dev/private/analysis/main.bin" \
          "$PWD/private/analysis/main.bin"
      cp -a "${generated}/gen" "$PWD/v552/gen"
      program_id=$(${pythonEnv}/bin/python -c 'import json; print(hex(json.load(open("${gameData}/dump.json"))["base_title_id"]))')
      substituteInPlace "$PWD/v552/runtime/src/game_sp2.cpp" \
        --replace-fail '0x01003BC0000A0000ull' "''${program_id}ull"
      cd "$PWD/v552"

      mkdir -p "$OLDPWD/private"
      cp -a "${generated}/analysis" "$OLDPWD/private/analysis"
      export SP2_V552_EXEFS="${gameData}/extract/exefs"
      export SP2_V552_DATA="$OLDPWD/private"
      ${pythonEnv}/bin/python build.py --jobs "$NIX_BUILD_CORES"

      runHook postBuild
    '';

    doCheck = true;
    checkPhase = ''
      runHook preCheck
      ${pythonEnv}/bin/python -c 'import os; from pathlib import Path; exe=Path("sp2-v552.exe"); assert exe.is_file(); assert os.path.getsize(exe) > 100 * 1024 * 1024; stream=exe.open("rb"); assert stream.read(2) == b"MZ"; stream.close(); assert all((Path("gen") / name / "report.txt").is_file() for name in ("main", "sdk"))'
      runHook postCheck
    '';

    installPhase = ''
      runHook preInstall
      mkdir -p "$out"
      install -Dm755 sp2-v552.exe "$out/sp2-v552.exe"
      runHook postInstall
    '';
  };

  nativeCompiled = stdenv.mkDerivation {
    pname = "sp2recomp-native";
    inherit version;

    nativeBuildInputs = [
      cmake
      file
      ninja
      pythonEnv
    ];

    buildInputs = [
      sdl3
      vulkan-headers
    ];

    dontConfigure = true;
    dontUnpack = true;
    enableParallelBuilding = true;

    buildPhase = ''
      runHook preBuild

      cp -r ${src}/v552 "$PWD/source"
      chmod -R u+w "$PWD/source"
      cp -a "${generated}/gen" "$PWD/source/gen"
      ${lib.optionalString buildIsLinux ''
        # Upstream's platform_linux.cpp is an unfinished headless experiment from an earlier port attempt; replace it
        # with the real Linux host layer (SDL3 window, gamepad and audio, Vulkan surface, POSIX faults).
        cp ${./native/platform_linux.cpp} "$PWD/source/runtime/src/platform_linux.cpp"
      ''}
      ${pythonEnv}/bin/python ${./native/patch-runtime.py} \
        "$PWD/source/runtime/src/nvn/nvn_shader_compile.cpp"
      ${pythonEnv}/bin/python ${./native/patch-warmup.py} "$PWD/source" ${platformFile}
      mkdir -p "$PWD/private"
      cp -a "${generated}/analysis" "$PWD/private/analysis"
      substituteInPlace "$PWD/source/patch_resolution.py" \
        --replace-fail \
          "/mnt/d/nintendo/hactool-1.4.0-win/s2_update_v552/exefs/main" \
          "${gameData}/extract/exefs/main" \
        --replace-fail \
          "/mnt/c/sp2stage/sp2-v552-dev/private/analysis/main.bin" \
          "$PWD/private/analysis/main.bin"
      program_id=$(${pythonEnv}/bin/python -c 'import json; print(hex(json.load(open("${gameData}/dump.json"))["base_title_id"]))')
      substituteInPlace "$PWD/source/runtime/src/game_sp2.cpp" \
        --replace-fail '0x01003BC0000A0000ull' "''${program_id}ull"

      cmake -S ${./native} -B "$PWD/build" -G Ninja \
        -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_PREFIX_PATH="${lib.getDev sdl3}" \
        -DSP2_SOURCE_ROOT="$PWD/source" \
        -DSP2_GEN_DIR="$PWD/source/gen" \
        -DSP2_VULKAN_INCLUDE="${vulkan-headers}/include" \
        -DSP2_DARWIN_COMPAT="${./native/darwin-compat.cpp}"
      cmake --build "$PWD/build" --target sp2recomp --parallel "$NIX_BUILD_CORES"

      runHook postBuild
    '';

    doCheck = true;
    checkPhase = ''
      runHook preCheck
      ${lib.optionalString buildIsDarwin ''
        ${file}/bin/file build/sp2recomp | grep -q 'Mach-O'
      ''}
      ${lib.optionalString buildIsLinux ''
        ${file}/bin/file build/sp2recomp | grep -q 'ELF 64-bit'
        # The host layer's patched entry point must load and reject unknown options.
        output="$(
          LD_LIBRARY_PATH="${
            lib.makeLibraryPath [
              sdl3
              vulkan-loader
            ]
          }" build/sp2recomp --install-check 2>&1
        )" && {
          echo "Expected sp2recomp to reject an unknown command-line option" >&2
          exit 1
        }
        grep -q "usage: sp2recomp" <<<"$output"
      ''}
      runHook postCheck
    '';

    installPhase = ''
      runHook preInstall
      mkdir -p "$out/bin"
      install -Dm755 build/sp2recomp "$out/bin/sp2recomp"
      runHook postInstall
    '';
  };

  nativeShaderCache = stdenv.mkDerivation {
    pname = "sp2recomp-native-shaders";
    inherit version;

    nativeBuildInputs = [ unzip ];

    dontConfigure = true;
    dontUnpack = true;

    buildPhase = ''
      runHook preBuild

      export HOME="$TMPDIR/home"
      export DOTNET_CLI_TELEMETRY_OPTOUT=1
      mkdir -p "$HOME"

      unzip -q ${releaseArchive} -d "$TMPDIR/shader-release"
      shader_tools="$TMPDIR/shader-release/sp2recomp-v${version}-Windows-x64/tools/shader-compiler"
      mkdir -p "$PWD/shader-cache/cache"
      NX_DATA_ROOT="${gameData}" \
      RECOMPLAUNCHER_DATA="$PWD/shader-cache" \
      NX_SHADER_COMPILER_ROOT="$shader_tools" \
      SP2_DOTNET="${dotnetCorePackages.sdk_10_0}/bin/dotnet" \
      SP2_SPIRV_VAL="${spirv-tools}/bin/spirv-val" \
        "${nativeCompiled}/bin/sp2recomp" --compile-shaders-only

      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      mkdir -p "$out"
      cp -a "$PWD/shader-cache/cache/spirv" "$out/spirv"
      runHook postInstall
    '';
  };

  # The native Mach-O/ELF build is the packaged runtime on both hosts; windowsCompiled stays in passthru for the
  # upstream Windows x64 release target.
  compiled = nativeCompiled;
in
stdenv.mkDerivation (finalAttrs: {
  pname = "sp2recomp";
  inherit version;

  inherit src;

  nativeBuildInputs = [
    unzip
  ];

  dontConfigure = true;
  dontUnpack = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    app="$out/share/sp2recomp"
    mkdir -p "$app" "$out/bin"
    unzip -q ${releaseArchive} -d "$TMPDIR/release"
    release="$TMPDIR/release/sp2recomp-v${version}-Windows-x64"
    install -Dm644 "$release/runtime-LICENSE.txt" "$app/runtime-LICENSE.txt"
    cp -a "$release/licenses" "$app/licenses"
    mkdir -p "$app/tools"
    cp -a "$release/tools/shader-compiler" "$app/tools/shader-compiler"
    install -Dm644 "${generated}/modules.json" "$app/modules.json"

    mkdir -p "$app/game"
    cp -a "${generated}/analysis" "$app/game/analysis"
    cp -a "${gameData}/extract" "$app/game/extract"

    mkdir -p "$app/native" "$app/game/shader-cache"
    install -Dm755 "${compiled}/bin/sp2recomp" "$app/native/sp2recomp"
    # The runtime reads its shared UI font from data root; NX_SHARED_FONT points the wrapper here.
    install -Dm644 ${dejavu_fonts}/share/fonts/truetype/DejaVuSans.ttf "$app/game/fonts/shared.ttf"
    cp -a "${nativeShaderCache}/." "$app/game/shader-cache/"

    # One wrapper for both hosts: the runtime binary is native (Mach-O or ELF), so there is no Wine indirection.
    cat > "$out/bin/sp2recomp" <<'SCRIPT'
    #!@SHELL@
    set -eu
    app='@APP@'
    state="''${SP2_RECOMP_STATE_DIR:-''${XDG_DATA_HOME:-$HOME/.local/share}/sp2recomp}"
    mkdir -p "$state/cache" "$state/saves" "$state/logs"
    for item in analysis extract; do
      if [ ! -e "$state/$item" ] && [ ! -L "$state/$item" ]; then
        ln -s "$app/game/$item" "$state/$item"
      fi
    done
    if [ -d "$app/game/shader-cache/spirv" ] && [ ! -d "$state/cache/spirv" ]; then
      staging="$state/cache/.spirv-staging"
      ${coreutils}/bin/rm -rf -- "$staging"
      ${coreutils}/bin/mkdir -p "$staging"
      ${coreutils}/bin/cp -a "$app/game/shader-cache/spirv/." "$staging/"
      ${coreutils}/bin/chmod -R u+w "$staging"
      ${coreutils}/bin/mv "$staging" "$state/cache/spirv"
    fi
    if [ "$#" -eq 1 ] && [ "$1" = "--compile-shaders-only" ]; then
      default_data="$app/game"
    else
      default_data="$state"
    fi
    export NX_DATA_ROOT="''${NX_DATA_ROOT:-$default_data}"
    export RECOMPLAUNCHER_DATA="''${RECOMPLAUNCHER_DATA:-$state}"
    export NX_SHADER_COMPILER_ROOT="''${NX_SHADER_COMPILER_ROOT:-$app/tools/shader-compiler}"
    export NX_SHARED_FONT="''${NX_SHARED_FONT:-$app/game/fonts/shared.ttf}"
    export SP2_DOTNET='${dotnetCorePackages.sdk_10_0}/bin/dotnet'
    export SP2_SPIRV_VAL='${spirv-tools}/bin/spirv-val'
    export DYLD_LIBRARY_PATH='${
      lib.optionalString buildIsDarwin (
        lib.makeLibraryPath [
          sdl3
          vulkan-loader
          moltenvk
        ]
      )
    }'"''${DYLD_LIBRARY_PATH:+:$DYLD_LIBRARY_PATH}"
    export LD_LIBRARY_PATH='${
      lib.optionalString buildIsLinux (
        lib.makeLibraryPath [
          sdl3
          vulkan-loader
          alsa-lib
          libpulseaudio
        ]
      )
    }'"''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
    ${vkIcdLine}
    exec "$app/native/sp2recomp" "$@"
    SCRIPT
    substituteInPlace "$out/bin/sp2recomp" \
      --replace-fail '@SHELL@' '${stdenv.shell}' \
      --replace-fail '@APP@' "$app"
    chmod +x "$out/bin/sp2recomp"

    runHook postInstall
  '';

  passthru = {
    inherit
      src
      baseGame
      updateGame
      keys
      gameData
      generated
      compiled
      nativeCompiled
      nativeShaderCache
      windowsCompiled
      llvmMingw
      releaseArchive
      ;
    updateScript = writeShellApplication {
      name = "update-sp2recomp";
      runtimeInputs = [
        curl
        gnused
        jq
        nix
        nix-update
      ];
      text = ''
        tag=$(${curl}/bin/curl -fsSL https://api.github.com/repos/bangmcpe3321/sp2recomp/releases/latest \
          | ${jq}/bin/jq -r .tag_name)
        version="''${tag#v}"
        asset="https://github.com/bangmcpe3321/sp2recomp/releases/download/$tag/sp2recomp-v$version-Windows-x64.zip"
        hash=$(${nix}/bin/nix-prefetch-url --type sha256 "$asset")
        sri=$(${nix}/bin/nix hash convert --hash-algo sha256 --to sri "$hash")
        ${nix-update}/bin/nix-update --flake --version "$version" \
          --version-regex '^v([0-9.]+)$' sp2recomp "$@"
        ${gnused}/bin/sed -i \
          's|sha256-fefnxFZ60p6WfVy1pfOqMXdAj/KaRDO/XLiy9bQzs7k=|'"$sri"'|' \
          by-name/sp/sp2recomp/package.nix
      '';
    };
  };

  meta = {
    description = "Build-time recompilation and native runtime for Splatoon 2 v5.5.2";
    longDescription = ''
      Runs the upstream v5.5.2 generator and native build during `nix build`.
      The default game input is the `sp2` package; override `gameDump`,
      `baseGame`, `updateGame`, or `keys` to use another matching dump. The
      Wonder runtime is compiled as a native executable with SDL3 and the
      native shader translator: Mach-O against MoltenVK on Darwin, ELF against
      the system Vulkan loader on Linux.
    '';
    homepage = "https://github.com/bangmcpe3321/sp2recomp";
    license = lib.licenses.mit;
    mainProgram = "sp2recomp";
    platforms = [
      "x86_64-linux"
      "x86_64-darwin"
      "aarch64-darwin"
    ];
    sourceProvenance = [
      lib.sourceTypes.fromSource
      lib.sourceTypes.binaryNativeCode
    ];
  };
})
