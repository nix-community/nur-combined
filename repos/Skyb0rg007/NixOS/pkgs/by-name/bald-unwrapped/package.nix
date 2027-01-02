{
  lib,
  stdenv,
  fetchFromGitHub,
  rustPlatform,
  callPackage,
  llvmPackages_23,
  makeBinaryWrapper,
  pkg-config,
  versionCheckHook,
  nix-update-script,
  zstd,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "bald-unwrapped";
  version = "1.1.0-unstable-2026-12-30";
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "kevinheavey";
    repo = "bald";
    rev = "e843b517adc1105c9fd26e8c5ea879506b0cb078";
    hash = "sha256-vjXleg2A6X/d8ZWBwnxAM46peF/BYrwikkRMsr5GRL8=";
  };

  patches = [
    # Find GCC's LTO plugin where GCC installs it (libexec), not only where
    # Debian also links it (lib/gcc).
    # TODO: replace with the upstream commit once merged.
    ./gcc-lto-plugin-prog-name.patch
    # Read the symbol tables of LLVM 23 bitcode correctly.
    # TODO: replace with the upstream commit once merged.
    ./llvm-23-irsymtab-uncommon.patch
  ];

  cargoHash = "sha256-iBuxm6WWSWIEnSLQVxGc6KEXWq1gQwzFw9WAwC6GU0M=";

  env = {
    LLVM_CONFIG = lib.getExe' llvmPackages_23.libllvm.dev "llvm-config";
  }
  // lib.optionalAttrs stdenv.hostPlatform.isElf {
    # bald ties its relink caches to its own build ID. Without one it goes by
    # its file's size and times, and all files in the store have the same mtime.
    "CARGO_TARGET_${stdenv.hostPlatform.rust.cargoEnvVarTarget}_RUSTFLAGS" =
      "-C link-arg=-Wl,--build-id=sha1";
  };

  # nativeBuildInputs = [
  #   pkg-config
  # ];
  #
  # buildInputs = [
  #   llvmPackages_23.libllvm
  # ];

  # The repository is a workspace of ~1300 internal crates with no
  # default-members, so a bare `cargo build` builds all of them. Only build the
  # linker itself, as upstream's CI and README do.
  cargoBuildFlags = [
    "-p"
    "bald"
    "-p"
    "bald-lto-build"
  ];
  cargoTestFlags = [
    "-p"
    "bald"
  ];

  # The integration suite (~130 test binaries, ~7000 tests) takes hours and
  # wants cross toolchains, qemu and wine; it lives in passthru.tests instead.
  doCheck = false;

  nativeBuildInputs = [
    pkg-config
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [ makeBinaryWrapper ];

  # zstd-sys links the system zstd that pkg-config finds.
  buildInputs = [ zstd ];

  # Install the LTO helper (libbald-lto-<LLVM major>.so) beside bald, which
  # looks for it there. Otherwise bald unpacks the copy embedded in it into
  # ~/.cache, and fails Mach-O, PE and WebAssembly LTO links where that isn't
  # writable, as in Nix builds.
  postInstall = ''
    $out/bin/bald-lto-build --llvm-config "$LLVM_CONFIG" --cxx "$CXX" --install-dir $out/bin
  ''
  # ELF LTO loads LLVM's gold plugin, which bald can't find in nixpkgs by
  # itself. bald picks its flavor from argv[0], so keep that; a user's own
  # BALD_LLVM_PLUGIN still wins.
  + lib.optionalString stdenv.hostPlatform.isLinux ''
    wrapProgram $out/bin/bald --inherit-argv0 \
      --set-default BALD_LLVM_PLUGIN ${lib.getLib llvmPackages_23.libllvm}/lib/LLVMgold.so
  '';

  doInstallCheck = true;
  nativeInstallCheckInputs = [ versionCheckHook ];
  preVersionCheck = ''
    version=${builtins.head (lib.splitString "-" finalAttrs.version)}
  '';

  passthru = {
    updateScript = nix-update-script { extraArgs = [ "--version=branch" ]; };
    tests.cargo = callPackage ./cargo-tests.nix { bald-unwrapped = finalAttrs.finalPackage; };
  };

  meta = {
    description = "Fast linker for ELF, Mach-O, PE/COFF, and WebAssembly";
    homepage = "https://github.com/kevinheavey/bald";
    license = lib.licenses.mit;
    platforms = lib.platforms.unix;
    mainProgram = "bald";
    maintainers = [ lib.maintainers.skyesoss ];
  };
})
