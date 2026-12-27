{
  lib,
  rustPlatform,
  fetchFromGitHub,
  applyPatches,
  ambrosia,
  cmake,
  dbus,
  libdecor,
  libdrm,
  libgbm,
  libGL,
  libx11,
  libxcb,
  libxcursor,
  libxext,
  libxfixes,
  libxi,
  libxkbcommon,
  libxrandr,
  libxscrnsaver,
  libxtst,
  llvmPackages,
  patchelf,
  pkg-config,
  python3,
  systemdLibs,
  vulkan-loader,
  wayland,
  wayland-protocols,
  wayland-scanner,
  writers,
}:

let
  metal2vulkanRev = "028336e4ee8080a80cea4189b1b8688861f57958";
in
# The host library of the GPU that QEMU's reims-graphics-pci device gives macOS
# guests, and what an arm64 guest loads at boot to use it.
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "reims-vgpu";
  version = "0-unstable-2026-12-24";

  src = fetchFromGitHub {
    owner = "steelbrain";
    repo = "reims-vgpu";
    rev = "fbc266bdc6436aa819d450f164d24edefc5c318d";
    hash = "sha256-wfKvcCIJ36HwTykbTInfpPs0N/WZ/dYJ5rqTlL+E3bs=";
  };

  metal2vulkan = applyPatches {
    src = fetchFromGitHub {
      owner = "steelbrain";
      repo = "metal2vulkan";
      rev = metal2vulkanRev;
      hash = "sha256-hGw7iJ1L7vyhHMLWEGY6UOzjOU+3gy1cdufSmEEpxpU=";
    };
    patches = [ ./metal2vulkan-optional-features.patch ];
  };

  patches = [ ./realtime-encoder.patch ];

  cargoHash = "sha256-I4pUG5GuDcQCqjL1Ovcc1MoPMymBrHJSPlDcp+YoQsg=";

  # Upstream's Cargo.lock records metal2vulkan as a local path already. It is
  # copied, as its path ends up in the library. Upstream's cargo configuration
  # only holds flags of a nightly compiler, for build speed.
  postPatch = ''
    cp -r --no-preserve=mode "$metal2vulkan" ../metal2vulkan
    for crate in metal2vulkan metal2vulkan-runtime; do
      substituteInPlace Cargo.toml --replace-fail \
        "$crate = { git = \"https://github.com/steelbrain/metal2vulkan\", rev = \"${metal2vulkanRev}\" }" \
        "$crate = { path = \"../metal2vulkan/crates/$crate\" }"
    done
    rm .cargo/config.toml
  '';

  nativeBuildInputs = [
    cmake
    llvmPackages.clang-unwrapped
    llvmPackages.lld
    patchelf
    pkg-config
    python3
    wayland-scanner
  ];

  # For the display window's SDL, which is built from source and linked in.
  buildInputs = [
    dbus
    libdecor
    libdrm
    libgbm
    libGL
    libx11
    libxcb
    libxcursor
    libxext
    libxfixes
    libxi
    libxkbcommon
    libxrandr
    libxscrnsaver
    libxtst
    systemdLibs
    wayland
    wayland-protocols
  ];

  dontUseCmakeConfigure = true;

  buildPhase = ''
    runHook preBuild
    cargo run --offline --package xtask -- dist --out "$out"
    make -C firmware/ambrosia CC=clang LD=ld.lld
    runHook postBuild
  '';

  # The tests need a GPU.
  doCheck = false;

  installPhase = ''
    runHook preInstall

    # An arm64 guest's kexts, graphics driver and configuration, as Ambrosia's
    # bundle holds them. kvm.plist adds what a guest needs under KVM.
    (
      cd firmware/ambrosia
      python3 -I -B tools/stage-config.py --patches kvm.plist \
        "$out/share/reims-vgpu/ambrosia" config.plist build/ReimsGraphics.elf \
        ../../guest/prebuilt-arm64e/{Graft-arm64e,ReimsGraphics,RgfxGate}.kext
    )

    runHook postInstall
  '';

  # The Vulkan loader is opened at run time.
  postFixup = ''
    patchelf --add-rpath ${lib.makeLibraryPath [ vulkan-loader ]} "$out/bin/reims-vgpu-compile"
  '';

  # Writes the bundle that Ambrosia boots an arm64 guest with: this package's
  # kexts and driver, with the settings of each CONFIG, a config.plist or a
  # bundle that holds one. Arrays are added to those before them.
  passthru.makeAmbrosiaBundle =
    writers.writePython3Bin "make-ambrosia-bundle" { flakeIgnore = [ "E501" ]; }
      ''
        # usage: make-ambrosia-bundle OUTPUT CONFIG...
        import pathlib
        import plistlib
        import subprocess
        import sys
        import tempfile

        GUEST = pathlib.Path("${finalAttrs.finalPackage}/share/reims-vgpu/ambrosia")


        def settings(path):
            data = pathlib.Path(path).read_bytes()
            if data.startswith(b"070701"):  # a bundle, whose first file is config.plist
                size, name = (int(data[at:at + 8], 16) for at in (54, 94))
                start = (110 + name + 3) // 4 * 4
                data = data[start:start + size]
            return plistlib.loads(data)


        def merge(a, b):
            if isinstance(a, dict) and isinstance(b, dict):
                return a | {k: merge(a[k], v) if k in a else v for k, v in b.items()}
            return a + b if isinstance(a, list) and isinstance(b, list) else b


        output, *configs = sys.argv[1:]
        config = settings(GUEST / "config.plist")
        for path in configs:
            config = merge(config, settings(path))
        with tempfile.NamedTemporaryFile(suffix=".plist") as file:
            plistlib.dump(config, file, sort_keys=False)
            file.flush()
            command = ["${lib.getExe' ambrosia "ambrosia-bundle"}", "create", "--config", file.name, "--output", output]
            command += ["--driver", GUEST / "Drivers/ReimsGraphics.elf"]
            for kext in sorted((GUEST / "Kexts").iterdir()):
                command += ["--kext", kext]
            subprocess.run(command, check=True)
      '';

  # No updateScript on purpose: metal2vulkan, qemu-reims-vgpu and this package
  # move together, and a new set has to be tried on a guest first.
  meta = {
    description = "GPU for macOS guests of QEMU, rendered with Vulkan on the host";
    homepage = "https://github.com/steelbrain/reims-vgpu";
    license = with lib.licenses; [
      gpl2Plus
      lgpl3Plus
    ];
    sourceProvenance = with lib.sourceTypes; [
      fromSource
      binaryNativeCode # the guest's kexts, which only a Mac can build
    ];
    platforms = [ "aarch64-linux" ];
    maintainers = with lib.maintainers; [ codgician ];
  };
})
