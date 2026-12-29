{
  lib,
  stdenv,
  fetchFromGitHub,
  buildPackages,
  llvmPackages,
}:

let
  # The firmware runs on bare metal, for which nixpkgs' rustc has no libcore.
  targetPlatform = lib.systems.elaborate {
    config = "aarch64-none-elf";
    rust.rustcTarget = "aarch64-unknown-none";
  };
  rust = buildPackages.rust.override {
    stdenv = buildPackages.stdenv.override { inherit targetPlatform; };
  };
  rustPackages = rust.packages.stable.overrideScope (
    _: prev: {
      rustc-unwrapped =
        (prev.rustc-unwrapped.override {
          stdenv = prev.rustc-unwrapped.stdenv.override { inherit targetPlatform; };
        }).overrideAttrs
          {
            # The hooks would take minutes for the links to all of Rust's
            # documentation.
            dontRewriteSymlinks = true;
            dontCheckForBrokenSymlinks = true;
          };
    }
  );
  rustPlatform = buildPackages.makeRustPlatform rustPackages;
in
stdenv.mkDerivation (finalAttrs: {
  pname = "ambrosia";
  version = "0.1.6-unstable-2026-12-28";

  src = fetchFromGitHub {
    owner = "steelbrain";
    repo = "ambrosia";
    rev = "b8d29685fbc0512debcdeaf3a77f757eac95337e";
    hash = "sha256-4XnFF4NskgpEyxzCnM5acK7qlhQtfEzofMfL9NT8RMY=";
  };

  patches = [
    ./device-tree.patch
    ./redirect-sysctl.patch
  ];

  cargoDeps = rustPlatform.fetchCargoVendor {
    inherit (finalAttrs) pname version src;
    hash = "sha256-v1wDBdaFjA8ZcamMYNJ2MFldcssDNnerlDPlBD1RIbE=";
  };

  strictDeps = true;

  nativeBuildInputs = [
    rustPackages.rustc
    rustPackages.cargo
    rustPlatform.cargoSetupHook
    llvmPackages.bintools-unwrapped
  ];

  env.CARGO_TARGET_AARCH64_UNKNOWN_NONE_LINKER = "ld.lld";

  # The firmware builds from its own directory, whose .cargo/config.toml sets
  # the target and the linker script.
  buildPhase = ''
    runHook preBuild
    cargo build --offline --release -p ambrosia-bundle
    (cd crates/firmware && cargo build --offline --release)
    llvm-objcopy -O binary target/aarch64-unknown-none/release/ambrosia ambrosia.bin
    runHook postBuild
  '';

  doCheck = true;
  checkPhase = ''
    runHook preCheck
    cargo test --offline --release -p ambrosia -p ambrosia-bundle
    runHook postCheck
  '';

  installPhase = ''
    runHook preInstall
    install -Dm755 -t $out/bin target/release/ambrosia-bundle
    install -Dm644 -t $out/share/ambrosia ambrosia.bin
    install -Dm644 -t $out/share/doc/ambrosia LICENSE LICENSES/*
    runHook postInstall
  '';

  # No updateScript on purpose: a new version has to be tried on a guest first.
  meta = {
    description = "Boot firmware for arm64 macOS guests on QEMU's vmapple machine";
    homepage = "https://github.com/steelbrain/ambrosia";
    changelog = "https://github.com/steelbrain/ambrosia/blob/${finalAttrs.src.rev}/CHANGELOG.md";
    license = with lib.licenses; [
      gpl2Plus
      lgpl3Plus
    ];
    sourceProvenance = with lib.sourceTypes; [ fromSource ];
    platforms = [ "aarch64-linux" ];
    maintainers = with lib.maintainers; [ codgician ];
    mainProgram = "ambrosia-bundle";
  };
})
