{
  lib,
  stdenv,
  fetchFromGitHub,
  clang,
  cmake,
  ninja,
  pkg-config,
  python3,
  makeWrapper,
  SDL2,
  ffmpeg,
  glslang,
  spirv-cross,
  vulkan-headers,
  vulkan-loader,
  git,
  nix,
  nixfmt,
  writeShellApplication,
  # US disc BCUS98114 tree with decrypted input/EMAIN.ELF (or EBOOT.elf next to
  # PS3_GAME/). null => smoke/check-only build (compiles the Linux port without
  # a playable game lift). Upstream unlocks via Windows RPCS3; supply a
  # decrypted ELF for full builds.
  gameFiles ? null,
}:

let
  version = "0.8.13";
  src = fetchFromGitHub {
    owner = "mathewdouglas";
    repo = "Project-Tourline-5";
    rev = "2b1b8d1bd72a174432eca7091e9c43cf3ff88f52"; # tag v0.8.13
    hash = "sha256-A1JSvmpvmePT5DcxEpChu+XPxRs84Cmt9fUgx2AVADI=";
  };
  ps3recomp = fetchFromGitHub {
    owner = "sp00nznet";
    repo = "ps3recomp";
    rev = "5244db92669b54831c6d3ebb7a96d58c4dbfa6df";
    hash = "sha256-sDlh3wvo8Pl9HIQ17meaVQCFRLCbskfrEp0PsGivc7Y=";
  };

  pythonEnv = python3.withPackages (ps: [
    ps.capstone
    ps.construct
    ps.pycryptodome
    ps.tabulate
    ps.tqdm
  ]);

  checkOnly = gameFiles == null;
  gameFilesDir = if gameFiles == null then "" else toString gameFiles;
in
stdenv.mkDerivation {
  pname = "project-tourline-5";
  inherit version src;

  patches = [ ./linux-port.patch ];

  nativeBuildInputs = [
    clang
    cmake
    ninja
    pkg-config
    pythonEnv
    makeWrapper
  ];
  buildInputs = [
    SDL2
    ffmpeg
    glslang
    spirv-cross
    vulkan-headers
  ];

  strictDeps = true;
  dontUseCmakeConfigure = true;

  postPatch = ''
    cp -a ${ps3recomp} ps3recomp-tourline5
    chmod -R u+w ps3recomp-tourline5
    # Pin + patch path come from Tourline's config/ps3recomp.json (same as
    # scripts/setup_runtime.py). The cumulative patch is Windows/CRLF; normalise
    # it and every file it touches before applying (same as PGTA).
    ps3_patch="$(${lib.getExe python3} -c 'import json; print(json.load(open("config/ps3recomp.json"))["patch"])')"
    test -f "$ps3_patch"
    sed 's/\r$//' "$ps3_patch" > "$TMPDIR/ps3recomp-local.patch"
    sed -n 's|^+++ b/||p' "$TMPDIR/ps3recomp-local.patch" | sort -u | while read -r f; do
      if [ -f "ps3recomp-tourline5/$f" ]; then
        sed -i 's/\r$//' "ps3recomp-tourline5/$f"
      fi
    done
    patch --directory=ps3recomp-tourline5 --strip=1 --forward --silent < "$TMPDIR/ps3recomp-local.patch"
    patch --directory=ps3recomp-tourline5 --strip=1 --forward --silent < ${./ps3recomp-linux.patch}
  '';

  buildPhase = ''
    runHook preBuild

    export PS3RECOMP_DIR="$PWD/ps3recomp-tourline5"

    ${lib.optionalString (!checkOnly) ''
      ps3game=""
      for candidate in "${gameFilesDir}/PS3_GAME" "${gameFilesDir}"/*/PS3_GAME; do
        if [ -d "$candidate" ]; then ps3game="$candidate"; break; fi
      done
      if [ -z "$ps3game" ]; then
        echo "gameFiles must contain PS3_GAME/" >&2
        exit 1
      fi
      mkdir -p input analysis generated
      ln -sfn "$ps3game" input/pkg
      if [ -f "${gameFilesDir}/EMAIN.ELF" ]; then
        cp -L "${gameFilesDir}/EMAIN.ELF" input/EMAIN.ELF
      elif [ -f "${gameFilesDir}/EBOOT.elf" ]; then
        cp -L "${gameFilesDir}/EBOOT.elf" input/EMAIN.ELF
      else
        echo "Full Linux build needs a decrypted EMAIN.ELF or EBOOT.elf beside PS3_GAME/" >&2
        echo "(Tourline's Windows launcher unlocks via RPCS3; supply the ELF here.)" >&2
        exit 1
      fi
      echo BCUS98114-v104 > input/target

      ${lib.getExe pythonEnv} scripts/jumptables.py --write
      ${lib.getExe pythonEnv} scripts/code_labels.py --write
      T="$PS3RECOMP_DIR/tools"
      ${lib.getExe pythonEnv} "$T/find_functions.py" input/EMAIN.ELF --json \
        --seed-json config/extra_seeds_bcus98114_v104.json \
        --output analysis/functions.json
      ${lib.getExe pythonEnv} -c "import json; f=json.load(open('analysis/functions.json')); json.dump([x for x in f if int(x['start'],16) < 0x11752A4], open('analysis/functions_code.json','w'))"
      ${lib.getExe pythonEnv} scripts/gen_hle_stubs.py input/EMAIN.ELF analysis/hle_stubs.json
      ${lib.getExe pythonEnv} "$T/ppu_lifter.py" input/EMAIN.ELF \
        --functions analysis/functions_code.json \
        --output generated \
        --code-end 0x11752A4 \
        --header-name ppu_recomp.h \
        --source-name ppu_recomp.c \
        --hle-stubs analysis/hle_stubs.json
      ${lib.getExe pythonEnv} scripts/setjmp_patch.py
      ${lib.getExe pythonEnv} "$T/gen_hle_nids.py" --all --out src/gen/ppu_hle_nids.cpp
      if ls analysis/spu_miss/spujob_*.bin >/dev/null 2>&1; then
        ${lib.getExe pythonEnv} scripts/lift_spu_jobs.py
      fi
    ''}

    arch_flags="${lib.optionalString stdenv.hostPlatform.isx86_64 "-DCMAKE_C_FLAGS=-march=x86-64-v3 -DCMAKE_CXX_FLAGS=-march=x86-64-v3"}"
    cmake -S . -B build -G Ninja \
      -DCMAKE_BUILD_TYPE=Release \
      -DCMAKE_C_COMPILER=${clang}/bin/clang \
      -DCMAKE_CXX_COMPILER=${clang}/bin/clang++ \
      -DPS3RECOMP_DIR="$PS3RECOMP_DIR" \
      -DGT5P_TARGET=BCUS98114-v104 \
      -DGT5P_CHECK_ONLY=${if checkOnly then "ON" else "OFF"} \
      -DGT5P_ENABLE_SPU=${if checkOnly then "OFF" else "ON"} \
      $arch_flags \
      -DCMAKE_PREFIX_PATH="${glslang};${spirv-cross};${SDL2};${vulkan-headers}"
    cmake --build build --target gt5p --parallel "$NIX_BUILD_CORES"

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/libexec" "$out/bin" "$out/share/project-tourline-5"
    engine=
    for candidate in build/gt5 build/gt5p; do
      if [ -x "$candidate" ]; then engine="$candidate"; break; fi
    done
    if [ -z "$engine" ]; then
      engine="$(find build -maxdepth 1 -type f -executable ! -name '*.so*' | head -n1)"
    fi
    test -n "$engine"
    install -m755 "$engine" "$out/libexec/project-tourline-5"

    ${lib.optionalString (!checkOnly) ''
      mkdir -p "$out/share/project-tourline-5/vfs"
      ln -s "$(readlink -f input/pkg)" "$out/share/project-tourline-5/vfs/PS3_GAME"
      install -m644 input/EMAIN.ELF "$out/share/project-tourline-5/EMAIN.ELF"
    ''}

    makeWrapper "$out/libexec/project-tourline-5" "$out/bin/project-tourline-5" \
      --prefix LD_LIBRARY_PATH : ${
        lib.makeLibraryPath [
          ffmpeg
          vulkan-loader
          SDL2
        ]
      } \
      ${
        if checkOnly then
          ''
            --run 'echo "project-tourline-5: smoke/check-only Linux port (no game lift)." >&2' \
            --run 'echo "Override gameFiles with a BCUS98114 tree + decrypted EMAIN.ELF for play." >&2'
          ''
        else
          ''
            --run 'data="''${XDG_DATA_HOME:-$HOME/.local/share}/project-tourline-5"; mkdir -p "$data/hdd0" "$data/logs" "$data/shadercache"; export PS3_HDD0_ROOT="$data/hdd0"; export PS3RECOMP_SPIRV_CACHE="''${PS3RECOMP_SPIRV_CACHE:-$data/shadercache}"; cd "$data"' \
            --set PS3_VFS_ROOT "$out/share/project-tourline-5/vfs" \
            --add-flags "$out/share/project-tourline-5/EMAIN.ELF"
          ''
      }

    runHook postInstall
  '';

  passthru = {
    inherit gameFiles checkOnly;
    updateScript = writeShellApplication {
      name = "update-project-tourline-5";
      runtimeInputs = [
        git
        nix
        nixfmt
        python3
      ];
      text = ''
        exec python ${./update.py}
      '';
    };
  };

  meta = {
    description =
      if checkOnly then
        "Project Tourline 5 Linux Vulkan port (smoke/check-only; override gameFiles for a full lift)"
      else
        "Project Tourline 5 Linux Vulkan native build (GT5 static recompilation)";
    longDescription = ''
      Linux native build of mathewdouglas/Project-Tourline-5 with a Vulkan RSX
      backend (ps3recomp). Upstream is Windows/D3D12-only; linux-port.patch
      wires CMake, present.cpp and Win32 UI stubs.

      Default nix build is GT5P_CHECK_ONLY (smoke title, verifies the port
      compiles). For a playable binary:

        pkgs.project-tourline-5.override {
          gameFiles = /path/to/BCUS98114;  # PS3_GAME/ + EMAIN.ELF
        }

      The Windows player ZIP run through Wine/Proton is project-tourline-5-windows.
    '';
    homepage = "https://github.com/mathewdouglas/Project-Tourline-5";
    changelog = "https://github.com/mathewdouglas/Project-Tourline-5/releases/tag/v${version}";
    license = lib.licenses.mit;
    mainProgram = "project-tourline-5";
    platforms = [ "x86_64-linux" ];
  };
}
