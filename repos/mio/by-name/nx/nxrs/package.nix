{
  lib,
  stdenv,
  stdenvNoCC,
  fetchFromGitHub,
  rustPlatform,
  pkg-config,
  glslang,
  alsa-lib,
  dav1d,
  ffmpeg,
  zstd,
  libopus,
  libvpx,
  gtk3,
  libxkbcommon,
  wayland,
  libx11,
  libxcb,
  libxcursor,
  libxi,
  libxrandr,
  vulkan-loader,
  sdl2-compat,
  llvmPackages,
  makeWrapper,
  python3,
  git,
  callPackage,
  curl,
  nix,
  writeShellApplication,
  xvfb-run,
  mesa,
}:
let
  version = "0.6.0-unstable-2026-12-12";
  rev = "5ddbac7e19c0d2d49f497b762634b2cd6fbe0072";
  src = fetchFromGitHub {
    owner = "ChrisColeTech";
    repo = "nxrs";
    inherit rev;
    hash = "sha256-CeVGFXE9oY49c+xnJHDWci8WkmdOsFKhxyI1HyZZi5Y=";
  };
  codecs = [
    alsa-lib
    dav1d
    ffmpeg
    libopus
    libvpx
    zstd
  ];
  runtimeLibs = codecs ++ [
    libx11
    libxcb
    libxcursor
    libxi
    libxrandr
    libxkbcommon
    wayland
    vulkan-loader
    sdl2-compat
  ];
  launcher = rustPlatform.buildRustPackage {
    pname = "nxrs-launcher";
    inherit src version;
    cargoRoot = "src/launcher";
    buildAndTestSubdir = "src/launcher";
    cargoHash = "sha256-ecRLYj+ncfNGIYlIn8/iWMlFuKNQgbe5HdPD4XRnTiU=";
    cargoBuildFlags = [
      "--bin"
      "nxrs"
    ];
    env.NXRS_VERSION = version;
    nativeBuildInputs = [ pkg-config ];
    buildInputs = [ gtk3 ];
    nativeCheckInputs = [
      makeWrapper
      xvfb-run
    ];
    preCheck = ''
      export LD_LIBRARY_PATH=${lib.makeLibraryPath runtimeLibs}
      export VK_DRIVER_FILES=${mesa}/share/vulkan/icd.d/lvp_icd.x86_64.json
      export XDG_RUNTIME_DIR="$TMPDIR/runtime"
      install -d -m700 "$XDG_RUNTIME_DIR"

      makeWrapper "$(command -v xvfb-run)" "$TMPDIR/check-bin/cargo" \
        --add-flags "-a $(command -v cargo)"
      checkPath="$PATH"
      export PATH="$TMPDIR/check-bin:$PATH"
    '';
    postCheck = ''export PATH="$checkPath"'';
  };
  shaderTranslator = callPackage ./shaders.nix { inherit src version; };
  engine = rustPlatform.buildRustPackage {
    pname = "nxrs-engine";
    cargoDepsName = "nxrs-${version}";
    inherit src version;
    cargoHash = "sha256-1cgwwVrTmrrPHqP5ol2UwCAZimo+GhKllDasXtrGVrU=";
    cargoBuildFlags = [
      "-p"
      "nxrs-cli"
      "-p"
      "front"
      "-p"
      "front3ds"
      "-p"
      "runtime"
    ];
    cargoTestFlags = [
      "-p"
      "nxrs-cli"
    ];
    nativeBuildInputs = [
      pkg-config
      glslang
    ];
    buildInputs = codecs;

    postPatch = ''
      substituteInPlace src/cli/src/main.rs \
        --replace-fail 'dirs.iter().any(|d| {' 'dirs.iter().map(std::path::PathBuf::from).chain(std::env::var_os("LD_LIBRARY_PATH").iter().flat_map(std::env::split_paths)).any(|d| {'
      # Probe only files for 3DS magic. Switch ExeFS directories go to the package reader.
      # The Linux loader derives its sidecar names from its executable basename.
      substituteInPlace src/cli/src/pipeline.rs \
        --replace-fail 'fn is_3ds(input: &Path) -> Result<bool> {' 'fn is_3ds(input: &Path) -> Result<bool> {
        if input.is_dir() {
            return Ok(false);
        }' \
        --replace-fail 'with(".exe")' 'with(std::env::consts::EXE_SUFFIX)'
    '';

    installPhase = ''
      runHook preInstall
      artifacts=target/${stdenv.hostPlatform.rust.rustcTarget}/release
      mkdir -p "$out"
      cp "$artifacts"/{nxrs-build,libnxfront.a,libnxfront3ds.a,libnxrt.a} "$out/"
      runHook postInstall
    '';
  };
in
stdenvNoCC.mkDerivation {
  pname = "nxrs";
  inherit src version;
  nativeBuildInputs = [
    git
    makeWrapper
    python3
  ];
  dontConfigure = true;
  dontBuild = true;

  postPatch = ''
    substituteInPlace scripts/package_engine.py \
      --replace-fail "head or 'unknown'" "head or '${lib.substring 0 12 rev}'"
  '';

  installPhase = ''
    runHook preInstall
    python3 -I scripts/package_engine.py --platform linux \
      --target ${engine} \
      --xlate ${shaderTranslator}/bin/dmsh_xlate --out dist

    dest="$out/libexec/nxrs"
    install -Dm755 ${launcher}/bin/nxrs "$dest/nxrs"
    cp -r dist/stage/nxrs-engine "$dest/"

    wrapProgram "$dest/nxrs" \
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath runtimeLibs}
    wrapProgram "$dest/nxrs-engine/nxrs-build" \
      --prefix PATH : ${
        lib.makeBinPath [
          llvmPackages.clang
          llvmPackages.lld
        ]
      } \
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath runtimeLibs} \
      --prefix NXRS_LINK_LIBS ' ' "${
        lib.concatMapStringsSep " " (pkg: "-L${lib.getLib pkg}/lib") codecs
      } -lzstd -Wl,-rpath,${lib.makeLibraryPath runtimeLibs}"

    mkdir -p "$out/bin"
    ln -s "$dest/nxrs" "$out/bin/nxrs"
    ln -s "$dest/nxrs-engine/nxrs-build" "$out/bin/nxrs-build"
    runHook postInstall
  '';

  passthru = {
    inherit engine launcher shaderTranslator;
    updateScript = writeShellApplication {
      name = "update-nxrs";
      runtimeInputs = [
        curl
        git
        nix
        python3
      ];
      text = "exec python3 -P ${./update.py} \"$@\"";
    };
  };

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    "$out/bin/nxrs" --help
    doctor=$(NXRS_DATA_DIR="$TMPDIR/nxrs-data" "$out/bin/nxrs" --nxrs-doctor 2>&1) || [ "$?" -eq 1 ]
    for check in 'compiler' 'linker' 'runtime library' 'engine library' '3DS engine library'; do
      grep "^✓ $check: /nix/store/" <<< "$doctor" || { echo "$doctor"; exit 1; }
    done
    grep "^✓ Vulkan loader (libvulkan.so.1)" <<< "$doctor"
    grep "^✓ FFmpeg libavcodec" <<< "$doctor"
    "$out/bin/nxrs-build" contract | grep '^nxrs-contract '
    "$out/libexec/nxrs/nxrs-engine/tools/dmsh_xlate" --source-sha

    # Link a synthetic decrypted NCCH through the installed game builder.
    python3 - "$TMPDIR/smoke.cxi" <<'PYTHON'
    import struct
    import sys
    from pathlib import Path

    rom = bytearray(0x800)
    code = struct.pack("<III", 0xe3a00000, 0xef000003, 0xe12fff1e)
    rom[0x100:0x104] = b"NCCH"
    struct.pack_into("<Q", rom, 0x118, 0x000400000FF3DE00)
    rom[0x18f] = 4
    struct.pack_into("<I", rom, 0x1a0, 3)
    rom[0x200:0x204] = b"test"
    struct.pack_into("<III", rom, 0x210, 0x100000, 1, len(code))
    rom[0x600:0x605] = b".code"
    struct.pack_into("<I", rom, 0x60c, len(code))
    Path(sys.argv[1]).write_bytes(rom + code)
    PYTHON
    "$out/bin/nxrs-build" build "$TMPDIR/smoke.cxi" --out smoke --outdir "$TMPDIR/smoke-build" --jobs 2
    test -x "$TMPDIR/smoke-build/smoke"
    test -s "$TMPDIR/smoke-build/smoke_code.so"
    # Exercise the directory input path with an uncompressed synthetic Switch NSO.
    python3 - "$TMPDIR/switch" <<'PYTHON'
    import struct
    import sys
    from pathlib import Path

    exefs = Path(sys.argv[1]) / "exefs"
    exefs.mkdir(parents=True)
    code = struct.pack("<IIII", 0x14000002, 0x1000, 0xd40000e1, 0xd65f03c0)
    rodata = bytearray(0x100)
    struct.pack_into("<4siiiiii", rodata, 0, b"MOD0", 0x20, 0x2000, 0x2000, -0x1000, -0x1000, -0x1000)
    header = bytearray(0x100)
    header[:4] = b"NSO0"
    segments = [(0, code), (0x1000, rodata), (0x2000, bytes(0x10))]
    offset = len(header)
    for index, (address, data) in enumerate(segments):
        struct.pack_into("<III", header, 0x10 + index * 0x10, offset, address, len(data))
        struct.pack_into("<I", header, 0x60 + index * 4, len(data))
        offset += len(data)
    (exefs / "main").write_bytes(header + b"".join(data for _, data in segments))
    PYTHON
    "$out/bin/nxrs-build" build "$TMPDIR/switch" --no-shaders --out smoke-switch --outdir "$TMPDIR/switch-build" --jobs 2
    test -x "$TMPDIR/switch-build/smoke-switch"
    test -s "$TMPDIR/switch-build/smoke-switch_code.so"
    NXRS_MEMORY_CAP_GB=0 timeout 30 "$TMPDIR/switch-build/smoke-switch"
    runHook postInstallCheck
  '';

  meta = {
    description = "Static recompiler and launcher for Nintendo Switch games";
    homepage = "https://github.com/ChrisColeTech/nxrs";
    license = lib.licenses.mit;
    mainProgram = "nxrs";
    platforms = [ "x86_64-linux" ];
  };
}
