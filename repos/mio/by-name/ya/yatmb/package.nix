{
  lib,
  stdenv,
  fetchFromGitHub,
  rustPlatform,
  makeWrapper,
  makeDesktopItem,
  copyDesktopItems,
  python3,
  clang,
  lld,
  llvm,
  ninja,
  pkg-config,
  vulkan-headers,
  vulkan-loader,
  vulkan-memory-allocator,
  vulkan-validation-layers,
  sdl3,
  libopus,
  libvpx,
  dav1d,
  zstd,
  ffmpeg_7,
  nix,
  nix-update,
  writeShellApplication,
  yoshimb,
  gameDump ? yoshimb,
}:

let
  version = "0.6.3";

  src = fetchFromGitHub {
    owner = "STS78721";
    repo = "YATMB";
    tag = version;
    hash = "sha256-E10XM0JAikligjT7ziD9o3rsTkE8vENfYbr5hwcpfo8=";
  };

  rustTools = rustPlatform.buildRustPackage {
    pname = "yatmb-tools";
    inherit src version;

    cargoHash = "sha256-/ggkRfaNKS0tcpwQPouH4fSpr6OCrBep/BT1In7VM0g=";

    cargoBuildFlags = [
      "-p"
      "st-cli"
      "-p"
      "st-sm86-spirv"
    ];

    # Workspace also contains st-launcher (egui); we only need the CLI tools.
    doCheck = false;

    nativeBuildInputs = [ pkg-config ];
    buildInputs = [ zstd ];

    meta = {
      description = "SteelTemple st-recomp and ns2_xlate tools for YATMB";
      homepage = "https://github.com/STS78721/YATMB";
      license = lib.licenses.gpl3Plus;
      platforms = [
        "x86_64-linux"
        "aarch64-darwin"
      ];
    };
  };

  runtimeDeps = [
    vulkan-loader
    vulkan-validation-layers
    sdl3
    libopus
    libvpx
    dav1d
    zstd
    ffmpeg_7
    stdenv.cc.cc.lib
  ];

  runtimeLibPath = lib.makeLibraryPath (map lib.getLib runtimeDeps);
in
stdenv.mkDerivation (finalAttrs: {
  pname = "yatmb";
  inherit src version;

  patches = [
    ./nix.patch
    ./darwin.patch
  ];

  hardeningDisable = [ "all" ];
  dontPatchELF = true;

  nativeBuildInputs = [
    makeWrapper
    copyDesktopItems
    python3
    clang
    lld
    llvm
    ninja
    pkg-config
    rustTools
  ];

  buildInputs = [
    vulkan-headers
    vulkan-memory-allocator
  ]
  ++ runtimeDeps;

  # Upstream links -l:libstdc++.a on Linux; expose GCC's static libstdc++.
  NIX_LDFLAGS = lib.optionalString stdenv.hostPlatform.isLinux "-L${stdenv.cc.cc}/lib -rpath ${runtimeLibPath}";

  C_INCLUDE_PATH = lib.makeSearchPath "include" [
    vulkan-headers
    vulkan-memory-allocator
    sdl3.dev
    libopus.dev
    libvpx.dev
    dav1d.dev
    zstd.dev
    ffmpeg_7.dev
  ];

  CPLUS_INCLUDE_PATH = finalAttrs.C_INCLUDE_PATH;

  LIBRARY_PATH = lib.makeLibraryPath [
    vulkan-loader
    sdl3
    libopus
    libvpx
    dav1d
    zstd
    ffmpeg_7
    stdenv.cc.cc
  ];

  desktopItems = [
    (makeDesktopItem {
      name = "yatmb";
      desktopName = "Yoshi and the Mysterious Book";
      comment = "Native PC recompilation (SteelTemple YATMB)";
      exec = "yatmb";
      icon = "yatmb";
      categories = [ "Game" ];
    })
  ];

  buildPhase = ''
    runHook preBuild

    # Portable x86-64-v3 codegen on x86-64 hosts (no host autodetection / -march=native).
    ${lib.optionalString stdenv.hostPlatform.isLinux ''
      export ST_CPU_ARCH=v3
    ''}
    export HOME="$TMPDIR/home"
    mkdir -p "$HOME" toolchain/vma

    # Prefer the staged header over a network fetch in build_game.py.
    cp ${vulkan-memory-allocator}/include/vk_mem_alloc.h toolchain/vma/vk_mem_alloc.h

    dump=( "${gameDump}" )
    if [ -d "${gameDump}" ]; then
      dump=( "${gameDump}"/*.nup )
    fi
    if [ "''${#dump[@]}" -ne 1 ] || [ ! -f "''${dump[0]}" ]; then
      echo "Expected a .nup file or a directory containing one .nup in ${gameDump}" >&2
      exit 1
    fi
    nup="''${dump[0]}"

    echo "Using game dump: $nup"
    ${lib.optionalString stdenv.hostPlatform.isLinux ''
      echo "Portable ISA target: -march=x86-64-v3"
    ''}

    share="$out/share/yatmb"

    # All portable prep during nix build: ExeFS extract+verify, ARM64→C lift,
    # TOTKRFS2 direct-.nup RomFS index, and the native x86-64-v3 link.
    # GPU shader prewarm stays runtime-only (driver/GPU-specific, not arch-portable).
    st-recomp extract-nup "$nup" \
      --out build/extracted/yoshi102 \
      --only exefs \
      --overlay-update

    st-recomp verify-exefs \
      --exefs build/extracted/yoshi102/exefs \
      --expected tools/data/expected-yoshi102.json

    st-recomp lift \
      --exefs build/extracted/yoshi102/exefs \
      --out generated/yoshi102 \
      --patches recomp/patches-yoshi102.txt \
      --jobs "$NIX_BUILD_CORES"

    mkdir -p build/yoshi102
    st-recomp romfs-index \
      --romfs "$nup" \
      --out build/yoshi102 \
      --title-id 0400245021D2C000

    test -s build/yoshi102/romfs-index.bin
    test -s build/yoshi102/romfs_config.h
    # Direct-NUP index must be TOTKRFS2 (zero RomFS duplication).
    test "$(head -c 8 build/yoshi102/romfs-index.bin)" = "TOTKRFS2"

    # Bake final store paths into modules.c (not /build sandbox paths).
    python3 tools/build_game.py \
      --version yoshi102 \
      --gen generated/yoshi102 \
      --out build/yoshi102 \
      --exefs "$share/exefs" \
      --romfs "$share/romfs.nup" \
      --profile "$share/profile" \
      --expected tools/data/expected-yoshi102.json \
      --jobs "$NIX_BUILD_CORES"

    test -x build/yoshi102/yatmb
    ${lib.optionalString stdenv.hostPlatform.isLinux ''
      grep -F -- '-march=x86-64-v3' build/yoshi102/build.ninja
    ''}
    if grep -F -- '-march=native' build/yoshi102/build.ninja; then
      echo "refusing host-native codegen in build.ninja" >&2
      exit 1
    fi

    install -m755 ${rustTools}/bin/st-sm86-spirv build/yoshi102/ns2_xlate
    python3 -c 'import hashlib, sys; print(hashlib.sha256(open(sys.argv[1], "rb").read()).hexdigest())' \
      build/yoshi102/ns2_xlate > build/yoshi102/ns2_xlate.id

    printf '%s\n' "$nup" > build/yoshi102/romfs.nup.path

    runHook postBuild
  '';

  doCheck = true;
  checkPhase = ''
    runHook preCheck
    ${
      if stdenv.hostPlatform.isDarwin then "DYLD_LIBRARY_PATH" else "LD_LIBRARY_PATH"
    }="${runtimeLibPath}" \
      NS2_SHADER_CACHE="$TMPDIR/shader-cache" \
      NS2_INI="$TMPDIR/yatmb.ini" \
      YATMB_GPU=null \
      ./build/yoshi102/yatmb --selftest
    runHook postCheck
  '';

  installPhase = ''
    runHook preInstall

    share="$out/share/yatmb"
    mkdir -p "$share" "$out/bin" "$out/share/icons/hicolor/512x512/apps"

    install -m755 build/yoshi102/yatmb "$share/yatmb"
    install -m755 build/yoshi102/ns2_xlate "$share/ns2_xlate"
    install -m644 build/yoshi102/ns2_xlate.id "$share/ns2_xlate.id"
    install -m644 build/yoshi102/romfs-index.bin "$share/romfs-index.bin"
    install -m644 yatmb.ini.example "$share/yatmb.ini.example"
    install -m644 runtime/yatmb.png "$out/share/icons/hicolor/512x512/apps/yatmb.png"
    cp -R build/extracted/yoshi102/exefs "$share/exefs"

    nup="$(cat build/yoshi102/romfs.nup.path)"
    ln -s "$nup" "$share/romfs.nup"

    makeWrapper "$share/yatmb" "$out/bin/yatmb" \
      ${
        if stdenv.hostPlatform.isDarwin then
          "--prefix DYLD_LIBRARY_PATH :"
        else
          "--prefix LD_LIBRARY_PATH :"
      } "${runtimeLibPath}" \
      --set-default TOTK_EXEFS "$share/exefs" \
      --set-default TOTK_ROMFS "$share/romfs.nup" \
      --set-default TOTK_ROMFS_INDEX "$share/romfs-index.bin" \
      --set-default NS2_XLATE "$share/ns2_xlate" \
      --run '
        set -eu
        data="''${XDG_DATA_HOME:-$HOME/.local/share}/yatmb"
        cache="''${XDG_CACHE_HOME:-$HOME/.cache}/yatmb"
        config="''${XDG_CONFIG_HOME:-$HOME/.config}/yatmb"
        mkdir -p "$data/profile" "$cache/shader-cache" "$cache/mesa-cache" "$config"
        export TOTK_PROFILE_DIR="''${TOTK_PROFILE_DIR:-$data/profile}"
        export NS2_SHADER_CACHE="''${NS2_SHADER_CACHE:-$cache/shader-cache}"
        export TOTK_PIPELINE_CACHE="''${TOTK_PIPELINE_CACHE:-$cache/pipeline-cache.bin}"
        export MESA_SHADER_CACHE_DIR="''${MESA_SHADER_CACHE_DIR:-$cache/mesa-cache}"
        export NS2_INI="''${NS2_INI:-$config/yatmb.ini}"
        export YATMB_INI="''${YATMB_INI:-$NS2_INI}"
      '

    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    HOME="$(mktemp -d)" YATMB_GPU=null "$out/bin/yatmb" --selftest
    runHook postInstallCheck
  '';

  passthru = {
    inherit rustTools;
    updateScript = writeShellApplication {
      name = "update-yatmb";
      runtimeInputs = [
        nix
        nix-update
      ];
      text = ''
        exec ${python3}/bin/python3 ${./update.py} "$@"
      '';
    };
  };

  meta = {
    description = "Native PC recompilation of Yoshi and the Mysterious Book (Switch 2, 1.0.2)";
    homepage = "https://github.com/STS78721/YATMB";
    license = lib.licenses.gpl3Plus;
    mainProgram = "yatmb";
    platforms = [
      "x86_64-linux"
      "aarch64-darwin"
    ];
  };
})
