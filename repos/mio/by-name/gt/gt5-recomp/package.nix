{
  lib,
  stdenv,
  fetchFromGitHub,
  clang,
  cmake,
  coreutils,
  ffmpeg,
  glslang,
  makeWrapper,
  ninja,
  pkg-config,
  python3,
  git,
  nix,
  SDL2,
  spirv-cross,
  writeShellApplication,
  gameFiles ? null,
}:

let
  version = "0.1.227";
  src = fetchFromGitHub {
    owner = "MormonFTP-hub";
    repo = "gt5-recomp";
    rev = "4be0bda6fe0bced0ee760418e48bb7f26a69ef14";
    hash = "sha256-fdOz2EGyJw6Vltn++pw2ZfBWRB79W0/ijkLUeju4gxU=";
  };
  ps3recomp = fetchFromGitHub {
    owner = "sp00nznet";
    repo = "ps3recomp";
    rev = "4e8f3ca87a3e1d87bb83b8b7e9348fe2685cd514";
    hash = "sha256-Wkapb4/blCSu2bauwfBqb4UcQRHq3BJCvppO7xgsAyU=";
  };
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

  patches = [ ./macos-support.patch ];
  patchFlags = [
    "-p1"
    "--ignore-whitespace"
  ];

  nativeBuildInputs = [
    clang
    cmake
    coreutils
    makeWrapper
    ninja
    pkg-config
    pythonEnv
  ];
  buildInputs = [
    ffmpeg
    glslang
    SDL2
    spirv-cross
  ];

  strictDeps = true;

  postPatch = ''
    cp -a ${ps3recomp} ps3recomp
    chmod -R u+w ps3recomp
    patch --directory=ps3recomp --strip=1 < GT5/patches/ps3recomp.patch

    if [ -z "${gameFilesDir}" ]; then
      echo "Set gameFiles to a directory containing EBOOT.elf and PS3_GAME/; see the package README." >&2
      exit 1
    fi
    test -f ${gameFilesDir}/EBOOT.elf || {
      echo "gameFiles must contain a decrypted EBOOT.elf" >&2
      exit 1
    }
    test -f ${gameFilesDir}/PS3_GAME/PARAM.SFO || {
      echo "gameFiles must contain PS3_GAME/PARAM.SFO" >&2
      exit 1
    }
    test -f ${gameFilesDir}/PS3_GAME/USRDIR/GT.VOL || {
      echo "gameFiles must contain PS3_GAME/USRDIR/GT.VOL" >&2
      exit 1
    }
  '';

  dontConfigure = true;

  buildPhase = ''
    runHook preBuild

    root="$PWD"
    mkdir -p "$root/venv/bin" "$root/GT5/input" "$root/GT5/vfs"
    ln -s ${lib.getExe pythonEnv} "$root/venv/bin/python"
    ln -s ${gameFilesDir}/EBOOT.elf "$root/GT5/input/EBOOT.elf"
    ln -s ${gameFilesDir}/PS3_GAME "$root/GT5/vfs/PS3_GAME"

    (
      cd "$root/GT5"
      bash scripts/relift.sh
      cmake -S linux -B build-native -G Ninja \
        -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_C_COMPILER=${clang}/bin/clang \
        -DCMAKE_CXX_COMPILER=${clang}/bin/clang++ \
        -DGT5_CPU=sse42 \
        -DPS3RECOMP_DIR="$root/ps3recomp"
      cmake --build build-native --target gt5 --parallel "$NIX_BUILD_CORES"
    )

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/libexec" "$out/share/gt5-recomp" "$out/bin"
    install -m755 "$PWD/GT5/build-native/gt5" "$out/libexec/gt5"
    ln -s ${gameFilesDir}/EBOOT.elf "$out/share/gt5-recomp/EBOOT.elf"
    mkdir -p "$out/share/gt5-recomp/vfs"
    ln -s ${gameFilesDir}/PS3_GAME "$out/share/gt5-recomp/vfs/PS3_GAME"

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
    export PS3_VERBOSE=0
    export SPU_DMA_REPEAT_SECS=100000
    export SPURS_EXTRA_SPUS=2
    export GCM_PARK_GRACE_MS=600000
    export GCM_DRAIN_STAT=1
    export PAD_TRACE=1
    export PAD_BACKGROUND=1
    ${lib.optionalString stdenv.hostPlatform.isLinux ''
      export PS3RECOMP_VK_WINDOW=1
      export PS3RECOMP_VK_GUEST_PROGRAMS=1
      export PS3RECOMP_SPIRV_CACHE="$data/shadercache"
      export VK_DRAW_BATCH=1
      export PS3RECOMP_VK_NO_READBACK=1
      export PS3RECOMP_VK_ASYNC_SHADERS=1
    ''}
    cd "$data"
    exec "${placeholder "out"}/libexec/gt5" "${placeholder "out"}/share/gt5-recomp/EBOOT.elf" "$@"
    LAUNCHER
    chmod +x "$out/bin/gt5-recomp"
    wrapProgram "$out/bin/gt5-recomp" \
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [ ffmpeg ]} \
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
    description = "Gran Turismo 5 static recompilation for Linux and x86-64 macOS";
    homepage = "https://github.com/MormonFTP-hub/gt5-recomp";
    license = with lib.licenses; [
      mit
      unfree
    ];
    mainProgram = "gt5-recomp";
    platforms = [
      "x86_64-linux"
      "x86_64-darwin"
    ];
  };
}
