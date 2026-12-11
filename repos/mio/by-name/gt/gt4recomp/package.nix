{
  lib,
  clangStdenv,
  stdenv,
  fetchFromGitHub,
  cmake,
  git,
  glslang,
  ninja,
  pkg-config,
  python3,
  rustPlatform,
  sdl3,
  fontconfig,
  freetype,
  libx11,
  wayland,
  vulkan-headers,
  vulkan-loader,
  moltenvk,
  mesa,
  makeWrapper,
  gt4,
  gt4recomp-launcher,
  image ? gt4,
}:

let
  inherit (gt4recomp-launcher)
    src
    version
    donorPin
    wgslCargoLock
    ;

  donor = fetchFromGitHub {
    owner = "snuri00";
    repo = "ps2-web-recomp";
    inherit (donorPin) rev hash;
  };

  wgslSpirv = rustPlatform.buildRustPackage {
    pname = "gt4-wgsl-spirv";
    inherit version src;
    postUnpack = ''
      sourceRoot="$sourceRoot/tools/wgsl_spirv"
    '';
    cargoLock.lockFile = wgslCargoLock;
  };

  python = python3.withPackages (ps: [ ps.pycdlib ]);
in
clangStdenv.mkDerivation {
  pname = "gt4recomp";
  inherit version src;

  __noChroot = stdenv.hostPlatform.isDarwin;

  unpackCmd = ''
    if [ ! -d "$curSrc" ]; then
      echo "gt4recomp expects fetchFromGitHub to provide a source directory" >&2
      exit 1
    fi
    ${
      if stdenv.hostPlatform.isDarwin then
        ''/bin/cp -RX -- "$curSrc" "$(stripHash "$curSrc")"''
      else
        ''cp -r --preserve=timestamps --reflink=auto -- "$curSrc" "$(stripHash "$curSrc")"''
    }
  '';

  patches = [
    ./0001-verify-pinned-donor-archive.patch
    ./0002-default-to-packaged-disc.patch
    # Upstream moved the pinned inputs from docs/inputs to pins/, but the seed
    # manifest still names the old path.
    ./0003-seed-manifest-path.patch
    ./0004-drop-ini-executable.patch
    ./0005-darwin-native-producer.patch
    ./0006-default-native-race-resolution.patch
  ];

  strictDeps = true;
  nativeBuildInputs = [
    cmake
    git
    glslang
    makeWrapper
    ninja
    pkg-config
    python
    wgslSpirv
  ];
  buildInputs = [
    fontconfig
    freetype
    sdl3
    vulkan-headers
    vulkan-loader
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    libx11
    wayland
  ]
  ++ lib.optionals stdenv.hostPlatform.isDarwin [ moltenvk ];

  dontUseCmakeConfigure = true;
  enableParallelBuilding = true;

  postPatch = ''
    patchShebangs --build scripts tools/ee_producer
  '';

  buildPhase = ''
    runHook preBuild

    export CMAKE_BUILD_PARALLEL_LEVEL="$NIX_BUILD_CORES"
    root="$(pwd -P)"
    private="$root/private"
    prefix="$private/linux074"
    donor="$private/references/ps2-web-recomp"
    game="$out/libexec/gt4recomp"
    shaders="$out/share/gt4recomp/shaders"
    mkdir -p "$donor" "$private/tooling-venv/bin" "$private/fingerprint-check" "$game"
    ln -s ${lib.getExe python} "$private/tooling-venv/bin/python"

    # Upstream's source and capsule hashes were derived from a CRLF checkout.
    donorIndex="$TMPDIR/donor-index"
    cp -R --no-preserve=mode ${donor} "$donorIndex"
    git -C "$donorIndex" init -q
    git -C "$donorIndex" add --force --all
    git -C "$donorIndex" -c core.autocrlf=true checkout-index --all --prefix="$donor/"
    printf '%s\n' '${donorPin.rev}' > "$donor/.nix-donor-revision"

    # The default ISO has the expected CORE.GT4. Upstream verifies the
    # extracted file's size and digest when preparing the producer.
    python - ${lib.escapeShellArg (toString image)} "$private/fingerprint-check/CORE.GT4" <<'PY'
    import sys
    import pycdlib

    disc = pycdlib.PyCdlib()
    disc.open(sys.argv[1])
    try:
        disc.get_file_from_iso(sys.argv[2], iso_path="/CORE.GT4;1")
    finally:
        disc.close()
    PY

    tools/ee_producer/build_linux.sh "$root" "$prefix-ee-producer" "$(command -v "$CXX")"
    cmake -S . -B vu-build -G Ninja -DCMAKE_BUILD_TYPE=Release -DGT4_DONOR="$donor"
    cmake --build vu-build --target gt4_vu_recomp
    ${lib.optionalString stdenv.hostPlatform.isDarwin "export GT4_DARWIN_SURFACES=1\n"}
    GT4_LINUX_VU_RECOMP="$root/vu-build/gt4_vu_recomp" scripts/linux/v200-inputs.sh linux074
    gt4-wgsl-spirv "$donor/runtime/src/gs/gpu/gs.wgsl" "$shaders"

    cmake -S . -B game-build -G Ninja -DCMAKE_BUILD_TYPE=Release \
      -DGT4_DONOR="$donor" \
      -DGT4_LINUX_PRODUCER="$prefix-ee-producer" \
      -DGT4_LINUX_PORT_DIR="$prefix-port-hw" \
      -DGT4_LINUX_SHADER_DIR="$shaders" \
      -DGT4_LINUX_RUNTIME_CAPSULE="$prefix-frame-cost-runtime" \
      -DGT4_LINUX_VU1_GENERATED_DIR="$prefix-vu1-gen" \
      -DGT4_LINUX_VU0_GENERATED_DIR="$prefix-vu0-gen" \
      -DGT4_LINUX_LICENSE_GUARD="$prefix-frameskip-guard-runtime" \
      -DGT4_LINUX_GAME_UNITS="$prefix-release-units" \
      -DGT4_LINUX_USB_RUNTIME="$prefix-usb-runtime" \
      -DGT4_LINUX_MEMCARD_RUNTIME="$prefix-memcard-runtime" \
      -DGT4_LINUX_IPU_RUNTIME="$prefix-ipu-fast-runtime" \
      -DGT4_LINUX_SPU2_RUNTIME="$prefix-spu2-runtime" \
      -DGT4_LINUX_HW_GS=${if stdenv.hostPlatform.isDarwin then "OFF" else "ON"}
    cmake --build game-build --target gt4_linux_window

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    game="$out/libexec/gt4recomp"
    install -m755 game-build/gt4_linux_window "$game/"
    install -m644 private/linux074-ee-producer/SCUS_973.28.elf "$game/"
    ln -s ${lib.escapeShellArg (toString image)} "$game/disc.iso"
    makeWrapper "$game/gt4_linux_window" "$out/bin/gt4recomp" \
      ${
        if stdenv.hostPlatform.isDarwin then
          ''
            --prefix DYLD_LIBRARY_PATH : ${
              lib.makeLibraryPath [
                vulkan-loader
                moltenvk
              ]
            } \
            --set VK_DRIVER_FILES ${moltenvk}/share/vulkan/icd.d/MoltenVK_icd.json
          ''
        else
          ''
            --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [ vulkan-loader ]}
          ''
      }

    runHook postInstall
  '';

  doInstallCheck = stdenv.hostPlatform.isLinux;
  installCheckPhase = lib.optionalString stdenv.hostPlatform.isLinux ''
    runHook preInstallCheck

    unset XDG_CONFIG_HOME XDG_DATA_HOME XDG_CACHE_HOME GT4_FORCE_480P
    export HOME="$(mktemp -d)"
    export VK_DRIVER_FILES="${mesa}/share/vulkan/icd.d/lvp_icd.x86_64.json"
    log="$TMPDIR/gt4recomp-smoke.log"
    timeout 60 "$out/bin/gt4recomp" --no-window --frames 1 2>"$log"
    test -f "$HOME/.config/gt4recomp/game.ini"
    ! grep -Fq "[display] GT4_FORCE_480P: races held at 480p" "$log"

    runHook postInstallCheck
  '';

  passthru = {
    inherit image;
    hostTests = gt4recomp-launcher;
    inherit (gt4recomp-launcher) updateScript;
  };

  meta = {
    description = "Statically recompiled native Linux and macOS build of Gran Turismo 4";
    longDescription = ''
      Recompiles Gran Turismo 4 from the selected PS2 disc image during the
      Nix build. The default image comes from the gt4 package. Override the
      image argument to use another ISO with the same pinned CORE.GT4.
    '';
    homepage = "https://github.com/escarneiro/gt4-staticrecomp/tree/main";
    license = with lib.licenses; [
      mit
      unfree
    ];
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    mainProgram = "gt4recomp";
    platforms = [
      "x86_64-linux"
      "aarch64-darwin"
    ];
  };
}
