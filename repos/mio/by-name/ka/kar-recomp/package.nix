{
  lib,
  stdenv,
  stdenvNoCC,
  callPackage,
  fetchFromGitLab,
  makeWrapper,
  clang,
  llvm,
  lld,
  ninja,
  python3,
  nix-update-script,
  vulkan-headers,
  vulkan-loader,
  vulkan-memory-allocator,
  vulkan-validation-layers,
  sdl3,
  libopus,
  libvpx,
  zstd,
  xxhash,
  git,
  fetchtorrent-high-peer-limit,
  gameDump ? fetchtorrent-high-peer-limit {
    url = "magnet:?xt=urn:btih:E268B321B9B26DF00E7218B0AA70DB71F18BCDE6";
    hash = "sha256-5U3bSZFtkTqh5E/ujgAHNsRTUId/o3gJ+1XX/1MmMFY";
  },
  cpu ? "v3",
}:

assert lib.assertOneOf "cpu" cpu [
  "v3"
  "noavx2"
];

let
  version = "0.2.10";

  src = fetchFromGitLab {
    domain = "gitlab.com";
    owner = "gooner-team";
    repo = "kar-recomp";
    tag = "v${version}";
    hash = "sha256-SVCmTEtHp3+yhN7hbugRddu5T6WwbRop24RSS2UNAWc=";
  };

  buildPython = python3.withPackages (ps: [
    ps.fonttools
    ps.lz4
    ps.numpy
  ]);

  runtimeDeps = [
    vulkan-loader
    vulkan-validation-layers
    sdl3
    libopus
    libvpx
    zstd
    xxhash
    stdenv.cc.cc.lib
  ];

  runtimeLibPath = lib.makeLibraryPath (map lib.getLib runtimeDeps);

  distSubdir = if cpu == "noavx2" then "linux-noavx2" else "linux";

  commonBuildEnv = {
    KAR_PORT_VERSION = version;
    OPENBLAS_NUM_THREADS = "1";
    # Embed runtime RUNPATH at link time instead of running patchelf, which corrupts
    # lld -no-pie executables' .dynstr/.gnu.version_r segment mapping.
    NIX_LDFLAGS = "-rpath ${runtimeLibPath}";
    C_INCLUDE_PATH = lib.makeSearchPath "include" [
      vulkan-headers
      sdl3.dev
      libopus.dev
      libvpx.dev
      zstd.dev
      xxhash
    ];
    CPLUS_INCLUDE_PATH = lib.makeSearchPath "include" [
      vulkan-headers
      sdl3.dev
      libopus.dev
      libvpx.dev
      zstd.dev
      xxhash
    ];
    LIBRARY_PATH = lib.makeLibraryPath [
      vulkan-loader
      sdl3
      libopus
      libvpx
      zstd
      xxhash
      stdenv.cc.cc
    ];
  };

  sm86Spec = callPackage ./sm86-spec.nix {
    inherit src version;
  };

  rustAccel = callPackage ./rust-accel.nix {
    inherit src version;
  };

  # Runtime-only binary (no game dump needed); also used to unpack .nx dumps when overridden.
  runtimeOnly = stdenv.mkDerivation {
    pname = "kar-recomp-runtime";
    inherit src version;

    hardeningDisable = [ "all" ];
    dontPatchELF = true;

    nativeBuildInputs = [
      clang
      llvm
      lld
      ninja
      buildPython
      git
    ];

    buildInputs = [
      vulkan-headers
      vulkan-memory-allocator
    ]
    ++ runtimeDeps;

    postPatch = ''
      mkdir -p scratchpad/vma
      cp ${vulkan-memory-allocator}/include/vk_mem_alloc.h scratchpad/vma/
    '';

    env = commonBuildEnv;

    buildPhase = ''
      runHook preBuild
      python3 tools/build/build.py \
        --dist \
        --runtime-only \
        --cpu "${cpu}" \
        --jobs "$NIX_BUILD_CORES"
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      install -Dm755 "build/dist/${distSubdir}/kar" "$out/bin/kar"
      runHook postInstall
    '';

    doInstallCheck = true;
    installCheckPhase = ''
      runHook preInstallCheck
      set +e
      out_msg=$("$out/bin/kar" --unpack 2>&1)
      rc=$?
      set -e
      if [ "$rc" -ne 2 ] || ! printf '%s' "$out_msg" | grep -q 'usage:.*--unpack'; then
        printf 'unexpected --unpack smoke output (rc=%s): %s\n' "$rc" "$out_msg" >&2
        exit 1
      fi
      runHook postInstallCheck
    '';

    meta = {
      description = "Runtime-only build of kar-recomp (Kirby Air Riders static recompilation)";
      homepage = "https://gitlab.com/gooner-team/kar-recomp";
      license = lib.licenses.mit;
      mainProgram = "kar";
      platforms = [ "x86_64-linux" ];
    };
  };

  shaders = callPackage ./shaders.nix {
    inherit
      src
      version
      sm86Spec
      rustAccel
      runtimeOnly
      gameDump
      ;
  };

  # Lifted game code library (kargame.so), runtime executable (kar), ExeFS, UI font, and phase table.
  # Kept separate from shaders so both heavy stages can build in parallel and wrapper tweaks stay instant.
  gameCode = stdenv.mkDerivation {
    pname = "kar-recomp-game";
    inherit src version;

    hardeningDisable = [ "all" ];
    dontPatchELF = true;

    nativeBuildInputs = [
      clang
      llvm
      lld
      ninja
      buildPython
      git
    ];

    buildInputs = [
      vulkan-headers
      vulkan-memory-allocator
    ]
    ++ runtimeDeps;

    # The build script looks for vk_mem_alloc.h under scratchpad/vma/.
    # The runtime binary the game runs is the one built here, so the decommitted-page fault fix is applied to this
    # source only; runtimeOnly builds it too, but only unpacks .nx dumps for the shader stage.
    postPatch = ''
      mkdir -p scratchpad/vma
      cp ${vulkan-memory-allocator}/include/vk_mem_alloc.h scratchpad/vma/
      patch -p1 < ${./0001-memory-give-back-decommitted-guest-pages.patch}
    '';

    env = commonBuildEnv;

    buildPhase = ''
      runHook preBuild

      # Expose the native Rust AArch64 lifter accelerator so recomp/gen.py runs in parallel via Rayon.
      mkdir -p build/rust
      ln -s ${rustAccel}/lib/ns2_recomp.so build/rust/ns2_recomp.so

      python3 ${./resolve-dump.py} \
        --root "$PWD" \
        --src "${gameDump}" \
        --runtime "${runtimeOnly}/bin/kar" \
        --extract-exefs "$PWD/build/exefs"

      romfs_src=$(python3 ${./resolve-dump.py} \
        --root "$PWD" \
        --src "${gameDump}" \
        --print-romfs)
      printf '%s\n' "$romfs_src" > build/romfs-path.txt

      python3 recomp/gen.py \
        --exefs "$PWD/build/exefs" \
        --jobs "$NIX_BUILD_CORES"

      python3 tools/build/build.py \
        --dist \
        --cpu "${cpu}" \
        --exefs "$PWD/build/exefs" \
        --romfs "$romfs_src" \
        --jobs "$NIX_BUILD_CORES"

      python3 tools/fonts/build_kar_font.py \
        --base runtime/ui/fonts/Roboto-Medium.ttf \
        --out "$PWD/build/kar-ui-font.ttf"

      ver_num=$(python3 recomp/versions.py --number "$PWD/build/exefs")
      python3 tools/prepare/seqnodes.py \
        --exefs "$PWD/build/exefs" \
        --out "$PWD/build/seq_nodes-''${ver_num}.tsv"

      runHook postBuild
    '';

    doCheck = true;
    checkPhase = ''
      runHook preCheck
      check_dir="$(mktemp -d)"
      ln -s "$PWD/build/dist/${distSubdir}/kargame.so" "$check_dir/kargame.so"
      ln -s "$PWD/build/dist/${distSubdir}/kargame.id" "$check_dir/kargame.id"
      KAR_GAME_DIR="$check_dir" \
        KAR_EXEFS="$PWD/build/exefs" \
        KAR_ROMFS="$(cat build/romfs-path.txt)" \
        "./build/dist/${distSubdir}/kar" --selftest
      KAR_GAME_DIR="$check_dir" \
        KAR_EXEFS="$PWD/build/exefs" \
        KAR_ROMFS="$(cat build/romfs-path.txt)" \
        "./build/dist/${distSubdir}/kar" --probe-cfg
      KAR_GAME_DIR="$check_dir" \
        KAR_EXEFS="$PWD/build/exefs" \
        KAR_ROMFS="$(cat build/romfs-path.txt)" \
        "./build/dist/${distSubdir}/kar" --probe-gfx-abi
      runHook postCheck
    '';

    installPhase = ''
      runHook preInstall

      mkdir -p "$out"
      install -Dm755 "build/dist/${distSubdir}/kar" "$out/kar"
      install -Dm755 "build/dist/${distSubdir}/kargame.so" "$out/kargame.so"
      install -Dm644 "build/dist/${distSubdir}/kargame.id" "$out/kargame.id"
      install -Dm644 build/kar-ui-font.ttf "$out/kar-ui-font.ttf"
      for f in build/seq_nodes-*.tsv; do
        install -Dm644 "$f" "$out/$(basename "$f")"
      done
      cp -r build/exefs "$out/exefs"
      ln -s "$(cat build/romfs-path.txt)" "$out/romfs"

      runHook postInstall
    '';
  };
in
stdenvNoCC.mkDerivation {
  pname = "kar-recomp";
  inherit version;

  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;
  dontPatchELF = true;

  nativeBuildInputs = [
    makeWrapper
  ];

  installPhase = ''
    runHook preInstall

    share="$out/share/kar-recomp"
    mkdir -p "$share" "$out/bin"

    ln -s "${gameCode}/kar" "$share/kar"
    ln -s "${gameCode}/kargame.so" "$share/kargame.so"
    ln -s "${gameCode}/kargame.id" "$share/kargame.id"
    ln -s "${gameCode}/kar-ui-font.ttf" "$share/kar-ui-font.ttf"
    for f in "${gameCode}"/seq_nodes-*.tsv; do
      [ -e "$f" ] && ln -s "$f" "$share/$(basename "$f")"
    done
    ln -s "${gameCode}/exefs" "$share/exefs"
    ln -s "${gameCode}/romfs" "$share/romfs"
    ln -s "${shaders}/spirv" "$share/spirv"
    ln -s "${shaders}/pipeline-pairs.bin" "$share/pipeline-pairs.bin"

    cat > "$out/bin/kar-recomp" <<'SCRIPT'
    #!/bin/sh
    set -eu
    data="''${XDG_DATA_HOME:-$HOME/.local/share}/kar-recomp"
    cache="''${XDG_CACHE_HOME:-$HOME/.cache}/kar-recomp"
    game_dir="''${KAR_GAME_DIR:-$data}"
    mkdir -p "$game_dir/profile" "$game_dir/logs" "$cache"
    ln -sfn "${placeholder "out"}/share/kar-recomp/kargame.so" "$game_dir/kargame.so"
    ln -sfn "${placeholder "out"}/share/kar-recomp/kargame.id" "$game_dir/kargame.id"
    for f in "${placeholder "out"}/share/kar-recomp"/seq_nodes-*.tsv; do
      [ -e "$f" ] && ln -sfn "$f" "$game_dir/$(basename "$f")"
    done
    if [ -z "''${KAR_PIPELINE_CACHE:-}" ]; then
      ln -sfn "${placeholder "out"}/share/kar-recomp/pipeline-pairs.bin" "$cache/pipeline-pairs.bin"
    fi
    export KAR_GAME_DIR="$game_dir"
    export KAR_EXEFS="''${KAR_EXEFS:-${placeholder "out"}/share/kar-recomp/exefs}"
    export KAR_ROMFS="''${KAR_ROMFS:-${placeholder "out"}/share/kar-recomp/romfs}"
    export KAR_SPIRV="''${KAR_SPIRV:-${placeholder "out"}/share/kar-recomp/spirv}"
    export KAR_PROFILE_DIR="''${KAR_PROFILE_DIR:-$game_dir/profile}"
    export KAR_PIPELINE_CACHE="''${KAR_PIPELINE_CACHE:-$cache/pipeline-cache.bin}"
    export KAR_UI_FONT="''${KAR_UI_FONT:-${placeholder "out"}/share/kar-recomp/kar-ui-font.ttf}"
    exec "${placeholder "out"}/share/kar-recomp/kar" "$@"
    SCRIPT
    chmod +x "$out/bin/kar-recomp"

    wrapProgram "$out/bin/kar-recomp" \
      --prefix LD_LIBRARY_PATH : "${runtimeLibPath}"

    cat > "$out/bin/kar-recomp-play" <<'SCRIPT'
    #!/bin/sh
    exec "${placeholder "out"}/bin/kar-recomp" --play "$@"
    SCRIPT
    chmod +x "$out/bin/kar-recomp-play"

    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    test_home="$(mktemp -d)"
    HOME="$test_home" "$out/bin/kar-recomp" --selftest
    HOME="$test_home" "$out/bin/kar-recomp" --probe-gfx-abi
    HOME="$test_home" "$out/bin/kar-recomp" --probe-fs
    runHook postInstallCheck
  '';

  passthru = {
    inherit
      src
      sm86Spec
      rustAccel
      shaders
      gameCode
      ;
    runtime = runtimeOnly;
    updateScript = nix-update-script { };
  };

  meta = {
    description = "Static recompilation of Kirby Air Riders (v1.3.3) for Linux";
    homepage = "https://gitlab.com/gooner-team/kar-recomp";
    license = lib.licenses.mit;
    mainProgram = "kar-recomp";
    platforms = [ "x86_64-linux" ];
  };
}
