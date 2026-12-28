{
  lib,
  rustPlatform,
  fetchFromGitHub,
  ambrosia,
  copyDesktopItems,
  llvmPackages,
  makeDesktopItem,
  pkg-config,
  qemu-reims-vgpu,
  reims-vgpu,
  vulkan-loader,
  zstd,
}:

# The program that creates and runs macOS guests on qemu-reims-vgpu.
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "reims-ctl";
  version = "0-unstable-2026-12-26";

  # Newer than reims-vgpu and QEMU, whose version cannot upgrade a guest's macOS
  # yet. A guest's driver only uses what the GPU of its host offers it.
  src = fetchFromGitHub {
    owner = "steelbrain";
    repo = "reims-vgpu";
    rev = "90f897692e59228d127b9c331949e4f53fce30c2";
    hash = "sha256-EhEj3JQ69jQCM27EixLnY50A/uYJA3C6OHbUMWH+YKM=";
  };

  cargoRoot = "crates/reims-ctl";
  buildAndTestSubdir = finalAttrs.cargoRoot;
  cargoHash = "sha256-cLhCy1vAxn6Sx2G19meAH4f8yLx1n6cwdbs6UrRc43M=";

  # Upstream's cargo configuration only holds flags of a nightly compiler, for
  # build speed. Instead of downloading a guest's firmware, it runs the packaged
  # one. NixOS keeps its GPU drivers in a directory of its own, and nixpkgs' Rust
  # comes without a linker.
  postPatch = ''
    rm .cargo/config.toml
    firmware=${ambrosia}/share/ambrosia/ambrosia.bin
    sed -i crates/reims-ctl/src/ambrosia.rs \
      -e 's|^pub const VERSION: &str = .*|pub const VERSION: \&str = "${ambrosia.version}";|' \
      -e "s|^pub const IMAGE_SHA256: &str = .*|pub const IMAGE_SHA256: \&str = \"$(sha256sum "$firmware" | cut -c1-64)\";|" \
      -e "/^pub fn path() -> PathBuf {/,/^}/c pub fn path() -> PathBuf { \"$firmware\".into() }"
    substituteInPlace crates/reims-ctl/src/gpu.rs --replace-fail \
      'let mut files = Vec::new();' \
      'dirs.push("/run/opengl-driver/share".into()); let mut files = Vec::new();'
    substituteInPlace crates/reims-ctl/build.rs --replace-fail \
      'Command::new(rust_lld()?)' 'Command::new("lld")'
  '';

  # It compiles the graphics driver that a guest's firmware loads.
  nativeBuildInputs = [
    copyDesktopItems
    llvmPackages.clang-unwrapped
    llvmPackages.lld
    pkg-config
  ];

  buildInputs = [ zstd ];

  # The form of upstream's releases: the commit's date and short hash.
  env.REIMS_VGPU_VERSION = "${lib.removePrefix "0-unstable-" finalAttrs.version}.${
    lib.substring 0 7 finalAttrs.src.rev
  }";

  # The tests need a GPU, and a checkout with its history.
  doCheck = false;

  # The tree of upstream's release, which reims-ctl finds its QEMU in. With
  # packaged.toml there it neither updates itself nor writes a desktop entry
  # into the home directory.
  postInstall = ''
    root=$out/libexec/reims-ctl
    mkdir -p "$root/bin"
    mv "$out/bin/reims-ctl" "$root/bin/"
    ln -s ../libexec/reims-ctl/bin/reims-ctl "$out/bin/reims-ctl"
    ln -s ${qemu-reims-vgpu} "$root/qemu"
    echo 'update = "nixos-rebuild switch"' > "$root/packaged.toml"
  '';

  # Opened at run time, to list the GPUs.
  postFixup = ''
    patchelf --add-rpath ${lib.makeLibraryPath [ vulkan-loader ]} "$out/libexec/reims-ctl/bin/reims-ctl"
  '';

  desktopItems = [
    (makeDesktopItem {
      # The app ID of the guests' windows, by which a desktop finds this entry.
      name = "reims-vgpu";
      desktopName = "reims-ctl";
      comment = "Create and start macOS VMs";
      exec = "reims-ctl";
      icon = "computer";
      terminal = true;
      categories = [ "System" ];
      startupWMClass = "reims-vgpu";
    })
  ];

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    export HOME=$(mktemp -d)
    "$out/bin/reims-ctl" --version | grep -F "$REIMS_VGPU_VERSION"
    # A build that could not compile the guest's driver only warns of it.
    { "$out/bin/reims-ctl" doctor || true; } > doctor
    grep '^ok *arm64 bundle' doctor
    grep '^ok *ambrosia: ${ambrosia.version} ${ambrosia}/' doctor
    test ! -e "$HOME/.local/share/applications"
    "$out/bin/reims-ctl" upgrade --help | grep -F -- --ipsw
    runHook postInstallCheck
  '';

  # No updateScript on purpose: see reims-vgpu.
  meta = {
    description = "Create, run and manage macOS guests with the reims-vgpu GPU";
    homepage = "https://github.com/steelbrain/reims-vgpu";
    inherit (reims-vgpu.meta) license platforms;
    sourceProvenance = with lib.sourceTypes; [
      fromSource
      binaryNativeCode # the guests' drivers, as upstream built them
    ];
    maintainers = with lib.maintainers; [ codgician ];
    mainProgram = "reims-ctl";
  };
})
