{
  lib,
  rustPlatform,
  applyPatches,
  fetchFromGitHub,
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
  patchelf,
  pkg-config,
  systemdLibs,
  vulkan-loader,
  wayland,
  wayland-protocols,
  wayland-scanner,
}:

let
  metal2vulkanRev = "00cbdd185e57d418cadcdcabf92f88a6f0104c5b";
in
# The host library of the GPU that QEMU's reims-graphics-pci device gives macOS
# guests. An arm64 guest boots with the drivers of reims-vgpu-guest.
rustPlatform.buildRustPackage {
  pname = "reims-vgpu";
  version = "0-unstable-2026-12-30";

  src = fetchFromGitHub {
    owner = "steelbrain";
    repo = "reims-vgpu";
    rev = "383581f9353dddb1d0ab76fc07f5e115801222ae";
    hash = "sha256-3nFAWd9RX7gyWG6r4f3xmG6uENK3AzBghFOkMXZ0+zw=";
  };

  metal2vulkan = applyPatches {
    src = fetchFromGitHub {
      owner = "steelbrain";
      repo = "metal2vulkan";
      rev = metal2vulkanRev;
      hash = "sha256-3wNA7xaU51eUZP2rfFEStQJMRo53jpIZ+bPcd7zpan0=";
    };
    patches = [ ./metal2vulkan-two-plane-textures.patch ];
  };

  patches = [
    ./encode-444.patch
    ./high-performance-screen-sharing.patch
    ./surfaces-in-place.patch
  ];

  cargoHash = "sha256-mAkWMtKllDVYBKjZzhkYTwyzsp1sUca4hP2cmjVp24g=";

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
    patchelf
    pkg-config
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

  # This installs the library as well.
  buildPhase = ''
    runHook preBuild
    cargo run --offline --package xtask -- dist --out "$out"
    runHook postBuild
  '';

  # The tests need a GPU.
  doCheck = false;

  dontCargoInstall = true;
  dontInstall = true;

  # The Vulkan loader is opened at run time.
  postFixup = ''
    patchelf --add-rpath ${lib.makeLibraryPath [ vulkan-loader ]} "$out/bin/reims-vgpu-compile"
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
    sourceProvenance = with lib.sourceTypes; [ fromSource ];
    platforms = [ "aarch64-linux" ];
    maintainers = with lib.maintainers; [ codgician ];
  };
}
