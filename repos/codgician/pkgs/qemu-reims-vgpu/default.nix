{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchFromGitLab,
  attr,
  bison,
  dtc,
  flex,
  glib,
  gnutls,
  libcap_ng,
  libpng,
  libseccomp,
  libslirp,
  libusb1,
  libva,
  libx11,
  libxkbcommon,
  meson,
  ninja,
  patchelf,
  perl,
  pixman,
  pkg-config,
  python3Packages,
  reims-vgpu,
  vulkan-loader,
  wayland,
  zlib,
  zstd,
}:

# QEMU with the vmapple machine's fixes for macOS guests and the
# reims-graphics-pci GPU. Only the emulator: libvirt and nixpkgs' QEMU bring
# the tools.
stdenv.mkDerivation (finalAttrs: {
  pname = "qemu-reims-vgpu";
  version = "11.2.0-unstable-2026-12-28";

  src = fetchFromGitHub {
    owner = "steelbrain";
    repo = "qemu-reims-vgpu";
    rev = "683ece2c4d80c9d3b4fc5cbf25176ab7b94d198b";
    hash = "sha256-xsZqHJrr6TETlc/igoV57DM9yP7qn+ISU2ViKvmfnT0=";
  };

  # A meson subproject that release archives contain.
  keycodemapdb = fetchFromGitLab {
    owner = "qemu-project";
    repo = "keycodemapdb";
    rev = "f5772a62ec52591ff6870b7e8ef32482371f22c6";
    hash = "sha256-GbZ5mrUYLXMi0IX4IZzles0Oyc095ij2xAsiLNJwfKQ=";
  };

  patches = [
    ./vmapple-virtio-serial.patch
    ./vmapple-bdif-drives.patch
  ];

  postPatch = ''
    cp -r $keycodemapdb subprojects/keycodemapdb
    chmod -R u+w subprojects/keycodemapdb
    patchShebangs .
  '';

  strictDeps = true;

  nativeBuildInputs = [
    bison
    flex
    meson
    ninja
    patchelf
    perl
    pkg-config
    python3Packages.distlib
    python3Packages.python
    python3Packages.setuptools
    python3Packages.wheel
  ];

  buildInputs = [
    attr
    dtc
    glib
    gnutls
    libcap_ng
    libpng
    libseccomp
    libslirp
    libusb1
    pixman
    reims-vgpu
    zlib
    zstd
  ];

  # QEMU's configure script and Makefile drive meson and ninja themselves.
  dontUseMesonConfigure = true;
  dontUseNinjaBuild = true;
  dontUseNinjaInstall = true;
  dontAddStaticConfigureFlags = true;
  enableParallelBuilding = true;

  configureFlags = [
    "--target-list=aarch64-softmmu"
    "--localstatedir=/var"
    "--sysconfdir=/etc"
    "--disable-download"
    "--disable-strip"
    "--disable-docs"
    "--disable-guest-agent"
    "--disable-tools"
    "--disable-gtk"
    "--disable-sdl"
    "--disable-tests"
    "--disable-vnc-jpeg"
    "--disable-werror"
    "--enable-gnutls"
    "--enable-kvm"
    "--enable-libusb"
    "--enable-png"
    "--enable-reims-vgpu"
    "--enable-seccomp"
    "--enable-slirp"
    "--enable-virtfs"
    "--enable-vnc"
    "--enable-zstd"
  ];

  # The device starts this program beside QEMU's own.
  postInstall = ''
    ln -s ${reims-vgpu}/bin/reims-vgpu-compile $out/bin/
  '';

  # The linked-in device opens these at run time.
  postFixup = ''
    patchelf --add-rpath ${
      lib.makeLibraryPath [
        libva
        libx11
        libxkbcommon
        vulkan-loader
        wayland
      ]
    } $out/bin/qemu-system-aarch64
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    $out/bin/qemu-system-aarch64 -machine help | grep -q '^vmapple '
    $out/bin/qemu-system-aarch64 -device help | grep -q 'name "reims-graphics-pci"'
    runHook postInstallCheck
  '';

  # No updateScript on purpose: see reims-vgpu.
  meta = {
    description = "QEMU for arm64 macOS guests with the reims-vgpu GPU";
    homepage = "https://github.com/steelbrain/qemu-reims-vgpu";
    license = lib.licenses.gpl2Plus;
    sourceProvenance = with lib.sourceTypes; [ fromSource ];
    platforms = [ "aarch64-linux" ];
    maintainers = with lib.maintainers; [ codgician ];
    mainProgram = "qemu-system-aarch64";
  };
})
