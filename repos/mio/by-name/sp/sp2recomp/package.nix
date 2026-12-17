{
  lib,
  stdenv,
  cmake,
  fetchFromGitHub,
  file,
  ninja,
  nstool,
  python3,
  python3Packages,
  rustPlatform,
  sp2,
  sp2recomp-launcher,
  spirv-tools,
  sdl3,
  unzip,
  vulkan-headers,
  vulkan-loader,
  dotnetCorePackages,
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
  inherit (sp2recomp-launcher)
    version
    src
    releaseArchive
    ;
  buildIsDarwin = stdenv.buildPlatform.isDarwin;
  buildIsLinux = stdenv.buildPlatform.isLinux;
  platformFile = if buildIsDarwin then "platform_mac.cpp" else "platform_linux.cpp";

  pythonEnv = python3.withPackages (packages: [
    packages.capstone
    packages.lz4
  ]);

  nsz = python3Packages.nsz.override { withGUI = false; };

  macosSensor = rustPlatform.buildRustPackage {
    pname = "sp2recomp-macos-sensor";
    version = "0.1.0";
    src = ./native/macos-sensor;
    cargoHash = "sha256-eGULKyjZ6DzaqCNjOzX5y+Xc+qZSu1njGr/ypR0TaXI=";
    doCheck = false;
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
      cp -a --reflink=auto game/extract "$out/extract"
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
      cp -a --reflink=auto gen "$out/gen"
      cp -a --reflink=auto "$OLDPWD/private/analysis" "$out/analysis"
      cp "$OLDPWD/modules.json" "$out/modules.json"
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

      cp -r --reflink=auto ${src}/v552 "$PWD/source"
      chmod -R u+w "$PWD/source"
      ${pythonEnv}/bin/python ${./native/patch-macos-layout.py} "$PWD/source"
      cp -a --reflink=auto "${generated}/gen" "$PWD/source/gen"
      ${lib.optionalString buildIsLinux ''
        # Upstream's platform_linux.cpp is an unfinished headless experiment from an earlier port attempt; replace it
        # with the real Linux host layer (SDL3 window, gamepad and audio, Vulkan surface, POSIX faults).
        cp ${./native/platform_linux.cpp} "$PWD/source/runtime/src/platform_linux.cpp"
      ''}
      ${pythonEnv}/bin/python ${./native/patch-runtime.py} \
        "$PWD/source/runtime/src/nvn/nvn_shader_compile.cpp"
      ${pythonEnv}/bin/python ${./native/patch-warmup.py} "$PWD/source" ${platformFile}
      # arm64: uintptr_t (unsigned long) and uint64_t (unsigned long long) are different types there, so
      # the v1.0.6 upload-invalidation header's multi-declarator `auto` cannot deduce both; split it. On
      # x86-64 both are unsigned long, so the original compiles and the split is a no-op.
      substituteInPlace "$PWD/source/runtime/src/nvn/upload_invalidation_bounds.h" \
        --replace-fail \
          'const auto first=begin>>page_shift,last=(begin+size-1)>>page_shift;' \
          'const auto first=begin>>page_shift; const auto last=(begin+size-1)>>page_shift;'
      mkdir -p "$PWD/private"
      cp -a --reflink=auto "${generated}/analysis" "$PWD/private/analysis"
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
        -DSP2_DARWIN_COMPAT="${./native/darwin-compat.cpp}" \
        ${lib.optionalString buildIsDarwin ''
          -DSP2_MACOS_SENSOR_LIB="${macosSensor}/lib/libsp2recomp_macos_sensor.a"
        ''}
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
      cp -a --reflink=auto "$PWD/shader-cache/cache/spirv" "$out/spirv"
      runHook postInstall
    '';
  };
in
# The complete playable Splatoon 2 v5.5.2 package: extracts the game dump,
# lifts both NSO modules to C++, compiles the native Wonder runtime, prebuilds
# the device-neutral SPIR-V shader cache, and bundles all game assets behind
# `sp2recomp-launcher`.
stdenv.mkDerivation {
  pname = "sp2recomp";
  inherit version;

  dontConfigure = true;
  dontUnpack = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    app="$out/share/sp2recomp"
    mkdir -p "$app/game/shader-cache" "$app/native" "$out/bin"

    install -Dm644 "${sp2recomp-launcher}/share/sp2recomp-launcher/runtime-LICENSE.txt" "$app/runtime-LICENSE.txt"
    install -Dm644 "${sp2recomp-launcher}/share/sp2recomp-launcher/launcher-LICENSE.txt" "$app/launcher-LICENSE.txt"
    cp -a --reflink=auto "${sp2recomp-launcher}/share/sp2recomp-launcher/licenses" "$app/licenses"
    install -Dm644 "${generated}/modules.json" "$app/modules.json"

    cp -a --reflink=auto "${generated}/analysis" "$app/game/analysis"
    cp -a --reflink=auto "${gameData}/extract" "$app/game/extract"
    install -Dm755 "${nativeCompiled}/bin/sp2recomp" "$app/native/sp2recomp"
    # The bundled cache is only the device-neutral part: SPIR-V keyed by the guest shader hash, which needs
    # no Vulkan device to build. A per-device pipeline cache (`pipelines_<vendor>_<device>.bin`) is never
    # bundled, since it only matches the GPU that wrote it; the runtime keeps those in the user state
    # directory and discards one that belongs to another GPU.
    cp -a --reflink=auto "${nativeShaderCache}/." "$app/game/shader-cache/"
    test -z "$(find "$app/game/shader-cache" -name 'pipelines_*.bin')"

    cat > "$out/bin/sp2recomp" <<'SCRIPT'
    #!@SHELL@
    set -eu
    export SP2_RECOMP_GAME_DIR="''${SP2_RECOMP_GAME_DIR:-@APP@/game}"
    export SP2_RECOMP_RUNTIME="''${SP2_RECOMP_RUNTIME:-@APP@/native/sp2recomp}"
    exec '@LAUNCHER@' "$@"
    SCRIPT
    substituteInPlace "$out/bin/sp2recomp" \
      --replace-fail '@SHELL@' '${stdenv.shell}' \
      --replace-fail '@APP@' "$app" \
      --replace-fail '@LAUNCHER@' '${sp2recomp-launcher}/bin/sp2recomp-launcher'
    chmod +x "$out/bin/sp2recomp"

    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck

    export HOME="$TMPDIR/home"
    mkdir -p "$HOME" "$TMPDIR/state/cache/spirv"
    # Exercise the full wrapper entry point (bin/sp2recomp -> sp2recomp-launcher -> native/sp2recomp).
    output="$(
      SP2_RECOMP_STATE_DIR="$TMPDIR/state" "$out/bin/sp2recomp" --install-check 2>&1
    )" && {
      echo "Expected sp2recomp to reject an unknown command-line option" >&2
      exit 1
    }
    grep -q "usage: sp2recomp" <<<"$output"
    test -L "$TMPDIR/state/analysis"
    test -L "$TMPDIR/state/extract"
    test -d "$TMPDIR/state/extract/romfs"

    runHook postInstallCheck
  '';

  passthru = {
    inherit
      src
      baseGame
      updateGame
      keys
      gameData
      generated
      nativeCompiled
      nativeShaderCache
      releaseArchive
      pythonEnv
      ;
    launcher = sp2recomp-launcher;
    # The native Mach-O/ELF build is the packaged runtime on both hosts. The Windows x64 target
    # cross-compiles the same pipeline in sp2recomp-windows, which reuses `pythonEnv` (the generator's
    # capstone/lz4 environment) and the generated tree above instead of defining its own copies.
    compiled = nativeCompiled;
    inherit (sp2recomp-launcher) updateScript;
  };

  meta = {
    description = "Build-time recompilation and playable native build of Splatoon 2 v5.5.2";
    longDescription = ''
      Runs the upstream v5.5.2 generator, native Wonder runtime build, and
      27,530-shader cache prebuild during `nix build`, and packages the
      recompiled runtime together with the extracted game assets behind
      `sp2recomp-launcher`. The default game input is the `sp2` package;
      override `gameDump`, `baseGame`, `updateGame`, or `keys` to use another
      matching dump. `sp2recomp --compile-shaders-only` verifies or fills the
      shader cache without starting the game.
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
    ];
  };
}
