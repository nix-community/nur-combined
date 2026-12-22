{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchurl,
  clang,
  cmake,
  coreutils,
  ffmpeg,
  glslang,
  makeWrapper,
  ninja,
  openssl,
  pkg-config,
  python3,
  git,
  nix,
  SDL2,
  spirv-cross,
  vulkan-headers,
  vulkan-loader,
  runCommand,
  writeShellApplication,
  requireFileT,
  gameFiles ? requireFileT {
    id = "C6D9874C17E29668C83DFF6D89D121844DC3F2BB";
    hash = "sha256-+FU/mxu2ii10bnm+RYE2DunNecqPQ2wZbCAxeOFsidk=";
  },
}:

let
  version = "0.1.268";
  src = fetchFromGitHub {
    owner = "MormonFTP-hub";
    repo = "gt5-recomp";
    rev = "ec445cfbc91f099b03d4aff04e9db07003ffc6d0";
    hash = "sha256-VkAXIDoqG/A/Sgl4FxbfhFeMKV+oJmnwAnB/vGsiZhs=";
  };
  ps3recomp = fetchFromGitHub {
    owner = "sp00nznet";
    repo = "ps3recomp";
    rev = "4e8f3ca87a3e1d87bb83b8b7e9348fe2685cd514";
    hash = "sha256-Wkapb4/blCSu2bauwfBqb4UcQRHq3BJCvppO7xgsAyU=";
  };
  # GT5/scripts/ps3_unlock.py unlocks the disc's EBOOT.BIN with key constants
  # read from RPCS3's source at the commit that script pins (KEY_COMMIT). Fetch
  # those two files as FODs so the sandboxed build can unlock with --offline;
  # update.py keeps these URLs and hashes in step with the script.
  ps3KeyVaultCpp = fetchurl {
    url = "https://raw.githubusercontent.com/RPCS3/rpcs3/29108e1cb4dc884ff88295831aed790278b7e75b/rpcs3/Crypto/key_vault.cpp";
    hash = "sha256-BIsDrd5vedVk1QAq+qMvackLy27FuNxTW2MdylQX6NE=";
  };
  ps3KeyVaultH = fetchurl {
    url = "https://raw.githubusercontent.com/RPCS3/rpcs3/29108e1cb4dc884ff88295831aed790278b7e75b/rpcs3/Crypto/key_vault.h";
    hash = "sha256-figwqTASeriwKR4+lA31AynPSGt/t1Zv24Q4ZIlI9Uo=";
  };
  ps3Keys = runCommand "ps3-unlock-keys" { } ''
    mkdir -p $out
    ln -s ${ps3KeyVaultCpp} $out/key_vault.cpp
    ln -s ${ps3KeyVaultH} $out/key_vault.h
  '';
  gameFilesDir = if gameFiles == null then "" else toString gameFiles;
  pythonEnv = python3.withPackages (ps: [
    ps.capstone
    ps.construct
    ps.pycryptodome
    ps.tabulate
    ps.tqdm
  ]);
in
stdenv.mkDerivation {
  pname = "gt5-recomp";
  inherit version src;

  patches = [
    ./macos-support.patch
    ./aarch64-darwin.patch
    ./linux-auto-detail.patch
  ];
  patchFlags = [
    "-p1"
    "--ignore-whitespace"
  ];

  # Upstream's GT5/linux/CMakeLists.txt (and gt5_ticks.cpp) use CRLF while our
  # patches are LF; patch refuses hunks whose context line endings differ.
  prePatch = ''
    sed -i 's/\r$//' GT5/linux/CMakeLists.txt GT5/src/gt5_ticks.cpp
  '';

  nativeBuildInputs = [
    clang
    cmake
    coreutils
    makeWrapper
    ninja
    openssl
    pkg-config
    pythonEnv
  ];
  buildInputs = [
    ffmpeg
    glslang
    SDL2
    spirv-cross
  ]
  ++ lib.optional stdenv.hostPlatform.isLinux vulkan-headers;

  strictDeps = true;

  postPatch = ''
    cp -a ${ps3recomp} ps3recomp
    chmod -R u+w ps3recomp
    patch --directory=ps3recomp --strip=1 < GT5/patches/ps3recomp.patch
    patch --directory=ps3recomp --strip=1 < ${./rotqbyi-microstep.patch}
    patch --directory=ps3recomp --strip=1 < ${./draw-engine-method-runs.patch}
    patch --directory=ps3recomp --strip=1 < ${./walker-phase-stats.patch}
    patch --directory=ps3recomp --strip=1 < ${./walker-2d-inline-run.patch}
    patch --directory=ps3recomp --strip=1 < ${./draw-engine-texture-skip.patch}
    patch --directory=ps3recomp --strip=1 < ${./vulkan-win-defaults.patch}
    patch --directory=ps3recomp --strip=1 < ${./metal-blend-constant.patch}
    patch --directory=ps3recomp --strip=1 < ${./metal-stencil-depth-color.patch}
    patch --directory=ps3recomp --strip=1 < ${./metal-present-region.patch}
    patch --directory=ps3recomp --strip=1 < ${./metal-color-region.patch}
    patch --directory=ps3recomp --strip=1 < ${./metal-readback-async.patch}
    ${lib.optionalString stdenv.hostPlatform.isLinux ''
      patch --directory=ps3recomp --strip=1 < ${./linux-resizable-window.patch}
    ''}
    ${lib.optionalString stdenv.hostPlatform.isAarch64 ''
      patch --directory=ps3recomp --strip=1 < ${./ps3recomp-aarch64.patch}
    ''}
    ${lib.optionalString stdenv.hostPlatform.isDarwin ''
      # AppKit and the Metal backend need the run loop on the main thread,
      # while boot_main ran the guest there and never serviced the main
      # queue. Run the guest on its own thread on macOS.
      patch --directory=ps3recomp --strip=1 < ${./darwin-stack-guard.patch}
      patch --directory=ps3recomp --strip=1 < ${./darwin-main-thread.patch}
      patch --directory=ps3recomp --strip=1 < ${./macos-keyboard.patch}
    ''}

    # macOS's /usr/lib/libcrypto.dylib aborts on load ("loading libcrypto in
    # an unsafe way") and both find_library() and a bare "libcrypto.dylib"
    # resolve to it, so the script's OpenSSL AES backend must try Nix's
    # libcrypto first and never the system one.
    ${lib.optionalString stdenv.hostPlatform.isDarwin ''
      substituteInPlace GT5/scripts/ps3_unlock.py \
        --replace-fail 'names = [path] if path else []' \
          'names = ["${lib.getLib openssl}/lib/libcrypto.dylib"] + ([path] if path and not path.startswith("/usr/lib/") else [])' \
        --replace-fail 'names += ["libcrypto.so.3", "libcrypto.so.1.1", "libcrypto.dylib"]' \
          'names += ["libcrypto.so.3", "libcrypto.so.1.1"]'
    ''}

    # Nixpkgs' non-interactive bash has no compgen builtin, so upstream's
    # `compgen -G` test always fails and the SPU jobs never get lifted.
    substituteInPlace GT5/scripts/relift.sh \
      --replace-fail \
        'if compgen -G "analysis/spu_miss/spujob_*.bin" > /dev/null; then' \
        'if ls analysis/spu_miss/spujob_*.bin > /dev/null 2>&1; then'
  '';

  dontConfigure = true;

  buildPhase = ''
    runHook preBuild

    # The `gt5` package is a disc image root: <TITLE_ID>/PS3_GAME/USRDIR/EBOOT.BIN,
    # with the executable still locked. Accept that layout as well as a directory
    # that already holds PS3_GAME/ and a decrypted EBOOT.elf.
    if [ -z "${gameFilesDir}" ]; then
      echo "Set gameFiles to the gt5 disc (or a directory containing PS3_GAME/); see the package README." >&2
      exit 1
    fi
    ps3game=""
    for candidate in "${gameFilesDir}/PS3_GAME" "${gameFilesDir}"/*/PS3_GAME; do
      if [ -d "$candidate" ]; then
        ps3game="$candidate"
        break
      fi
    done
    if [ -z "$ps3game" ]; then
      echo "gameFiles must contain PS3_GAME/, directly or under a title-id directory" >&2
      exit 1
    fi
    test -f "$ps3game/PARAM.SFO" || {
      echo "gameFiles must contain PS3_GAME/PARAM.SFO" >&2
      exit 1
    }
    test -f "$ps3game/USRDIR/GT.VOL" || {
      echo "gameFiles must contain PS3_GAME/USRDIR/GT.VOL" >&2
      exit 1
    }

    game="$TMPDIR/gamefiles"
    mkdir -p "$game"
    ln -s "$ps3game" "$game/PS3_GAME"
    if [ -f "${gameFilesDir}/EBOOT.elf" ]; then
      ln -s "${gameFilesDir}/EBOOT.elf" "$game/EBOOT.elf"
    else
      test -f "$ps3game/USRDIR/EBOOT.BIN" || {
        echo "gameFiles has neither EBOOT.elf nor PS3_GAME/USRDIR/EBOOT.BIN" >&2
        exit 1
      }
      ${lib.getExe pythonEnv} GT5/scripts/ps3_unlock.py eboot \
        "$ps3game/USRDIR/EBOOT.BIN" "$game/EBOOT.elf" \
        --keys-dir ${ps3Keys} --offline
    fi
    echo "$ps3game" > "$TMPDIR/ps3game-path"

    root="$PWD"
    mkdir -p "$root/venv/bin" "$root/GT5/input" "$root/GT5/vfs"
    ln -s ${lib.getExe pythonEnv} "$root/venv/bin/python"
    ln -s "$game/EBOOT.elf" "$root/GT5/input/EBOOT.elf"
    ln -s "$game/PS3_GAME" "$root/GT5/vfs/PS3_GAME"

    (
      cd "$root/GT5"
      bash scripts/relift.sh
      # -march=x86-64-v3 only applies to x86-64 hosts; on arm64 the CMake picks its own arm64 level.
      # GT5_PPU_NATIVE (+ DETAIL) is what setup.sh's GT5_LINUX_FULL turns on: Windows build-time
      # hooks so PS3_NO_MIRROR / PS3_NO_INTERIOR / PS3_RACE_CARS and the Detail rows actually act.
      arch_flags="${lib.optionalString stdenv.hostPlatform.isx86_64 "-DCMAKE_C_FLAGS=-march=x86-64-v3 -DCMAKE_CXX_FLAGS=-march=x86-64-v3 -DGT5_CPU=avx2"}"
      cmake -S linux -B build-native -G Ninja \
        -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_C_COMPILER=${clang}/bin/clang \
        -DCMAKE_CXX_COMPILER=${clang}/bin/clang++ \
        -DGT5_LINUX_DETAIL=ON \
        -DGT5_PPU_NATIVE=ON \
        $arch_flags \
        -DPS3RECOMP_DIR="$root/ps3recomp"
      cmake --build build-native --target gt5 --parallel "$NIX_BUILD_CORES"
    )

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/libexec" "$out/share/gt5-recomp" "$out/bin"
    install -m755 "$PWD/GT5/build-native/gt5" "$out/libexec/gt5"
    install -m644 "$TMPDIR/gamefiles/EBOOT.elf" "$out/share/gt5-recomp/EBOOT.elf"
    mkdir -p "$out/share/gt5-recomp/vfs"
    ln -s "$(cat "$TMPDIR/ps3game-path")" "$out/share/gt5-recomp/vfs/PS3_GAME"

    # Race-oriented defaults that cut CPU work on the RSX walker (the usual
    # bottleneck on Linux Vulkan). Overridable via the environment:
    #   - diag off: leave GCM_DRAIN_STAT and PAD_TRACE unset (ps3recomp checks
    #     getenv() != NULL, so setting them to 0 would turn them on)
    #   - no rear-view / bumper mirror pass: PS3_NO_MIRROR
    #   - fewer AI cars: PS3_RACE_CARS=6
    #   - no cockpit interiors: PS3_NO_INTERIOR
    #   - auto detail governor: GT5_AUTO_DETAIL (ported via linux-auto-detail.patch)
    cat > "$out/bin/gt5-recomp" <<'LAUNCHER'
    #!${stdenv.shell}
    set -eu
    data="''${XDG_DATA_HOME:-$HOME/.local/share}/gt5-recomp"
    mkdir -p "$data/hdd0" "$data/hdd1" "$data/logs" "$data/shadercache"
    export PS3_VFS_ROOT="${placeholder "out"}/share/gt5-recomp/vfs"
    export PS3_HDD0_ROOT="$data/hdd0"
    export PS3_HDD1_ROOT="$data/hdd1"
    export PS3_DEV_FLASH="$data/dev_flash"
    export PS3_TITLE="Gran Turismo 5 (recomp ${version})"
    export PS3_VERBOSE="''${PS3_VERBOSE:-0}"
    export SPU_DMA_REPEAT_SECS="''${SPU_DMA_REPEAT_SECS:-100000}"
    export SPURS_EXTRA_SPUS="''${SPURS_EXTRA_SPUS:-2}"
    export GCM_PARK_GRACE_MS="''${GCM_PARK_GRACE_MS:-600000}"
    export PAD_BACKGROUND="''${PAD_BACKGROUND:-1}"
    export PS3_NO_MIRROR="''${PS3_NO_MIRROR:-1}"
    export PS3_RACE_CARS="''${PS3_RACE_CARS:-6}"
    export PS3_NO_INTERIOR="''${PS3_NO_INTERIOR:-1}"
    export GT5_AUTO_DETAIL="''${GT5_AUTO_DETAIL:-1}"
    ${lib.optionalString stdenv.hostPlatform.isLinux ''
      export PS3RECOMP_VK_WINDOW="''${PS3RECOMP_VK_WINDOW:-1}"
      export PS3RECOMP_VK_GUEST_PROGRAMS="''${PS3RECOMP_VK_GUEST_PROGRAMS:-1}"
      export PS3RECOMP_SPIRV_CACHE="''${PS3RECOMP_SPIRV_CACHE:-$data/shadercache}"
      export VK_DRAW_BATCH="''${VK_DRAW_BATCH:-1}"
      export VK_DRAW_BATCH_MAX="''${VK_DRAW_BATCH_MAX:-2048}"
      export VK_SHADER_ASSIST_MS="''${VK_SHADER_ASSIST_MS:-500}"
      export VK_IMAGE_POOL_MB="''${VK_IMAGE_POOL_MB:-512}"
      export PS3RECOMP_VK_NO_READBACK="''${PS3RECOMP_VK_NO_READBACK:-1}"
      export PS3RECOMP_VK_ASYNC_SHADERS="''${PS3RECOMP_VK_ASYNC_SHADERS:-1}"
      # Vulkan opts default on in code now (vulkan-win-defaults.patch); keep the
      # same knobs overridable here. Set =0 to turn one off.
      #   VK_IMAGE_POOL: reuse released images (~900 create/free per race sec);
      #     one Linux report saw brief glitches with it on
      #   VK_RB_ASYNC / VK_PIPELINE_PREBUILD / VK_CONST_DIRECT: Windows defaults
      export VK_IMAGE_POOL="''${VK_IMAGE_POOL:-1}"
      export VK_RB_ASYNC="''${VK_RB_ASYNC:-1}"
      export VK_PIPELINE_PREBUILD="''${VK_PIPELINE_PREBUILD:-1}"
      export VK_CONST_DIRECT="''${VK_CONST_DIRECT:-1}"
    ''}
    cd "$data"
    exec "${placeholder "out"}/libexec/gt5" "${placeholder "out"}/share/gt5-recomp/EBOOT.elf" "$@"
    LAUNCHER
    chmod +x "$out/bin/gt5-recomp"
    wrapProgram "$out/bin/gt5-recomp" \
      --prefix LD_LIBRARY_PATH : ${
        lib.makeLibraryPath ([ ffmpeg ] ++ lib.optional stdenv.hostPlatform.isLinux vulkan-loader)
      } \
      --prefix DYLD_LIBRARY_PATH : ${lib.makeLibraryPath [ ffmpeg ]}

    runHook postInstall
  '';

  doCheck = false;

  passthru = {
    inherit gameFiles;
    updateScript = writeShellApplication {
      name = "update-gt5-recomp";
      runtimeInputs = [
        git
        nix
        python3
      ];
      text = ''
        exec python ${./update.py}
      '';
    };
  };

  meta = {
    description = "Gran Turismo 5 static recompilation for Linux and macOS (x86-64 and arm64), with race-oriented fast defaults";
    homepage = "https://github.com/MormonFTP-hub/gt5-recomp";
    license = with lib.licenses; mit;
    mainProgram = "gt5-recomp";
    platforms = [
      "x86_64-linux"
      "x86_64-darwin"
      "aarch64-darwin"
    ];
  };
}
