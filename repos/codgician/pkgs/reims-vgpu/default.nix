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
  metal2vulkanRev = "6d23d863b1248a81f5b801e3e359bd40ddc57153";
in
# The host library of the GPU that QEMU's reims-graphics-pci device gives macOS
# guests. An arm64 guest boots with the drivers of reims-vgpu-guest.
rustPlatform.buildRustPackage {
  pname = "reims-vgpu";
  version = "0-unstable-2026-12-30";

  src = fetchFromGitHub {
    owner = "steelbrain";
    repo = "reims-vgpu";
    rev = "2924cecdcda1e8cf6f8cffb8f0195a68fc2cc033";
    hash = "sha256-OsmeH2YDIBLsg/yAFYc5ZE5xxNy7q2PFnKjdhPqCgl0=";
  };

  metal2vulkan = applyPatches {
    src = fetchFromGitHub {
      owner = "steelbrain";
      repo = "metal2vulkan";
      rev = metal2vulkanRev;
      hash = "sha256-yDsj5HXFpU/iVpSeGpFHLL/g5Z+gFtbHny/IkZbYOfA=";
    };
    patches = [
      ./metal2vulkan-two-plane-textures.patch
      ./metal2vulkan-copies-past-an-edge.patch
    ];
  };

  patches = [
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
