{
  lib,
  rustPlatform,
  fetchCrate,
  pkg-config,
  zstd,
  versionCheckHook,
}:

let
  source = import ./sources/cargo-anneal.nix;
in
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "cargo-anneal";
  version = source.version;

  src = fetchCrate {
    pname = "cargo-anneal";
    version = finalAttrs.version;
    hash = source.hash;
  };

  cargoLock.lockFile = "${finalAttrs.src}/Cargo.lock";

  nativeBuildInputs = [ pkg-config ];
  buildInputs = [ zstd ];

  # Upstream runs the unit tests in the full workspace; the packaged crate
  # contains a test that expects the workspace-only ../../skills path.
  doCheck = false;

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    "$out/bin/cargo-anneal" skill list >/dev/null
    runHook postInstallCheck
  '';

  meta = {
    description = "Formally verify Rust programs in Lean 4";
    longDescription = ''
      Command-line interface for Anneal. This package does not bundle the
      Anneal toolchain archive; install anneal-bin separately or let
      `cargo anneal setup` download it. On NixOS the archive's binaries need a
      standard glibc loader path, such as nix-ld or an FHS environment.
    '';
    homepage = "https://github.com/google/anneal";
    changelog = "https://github.com/google/anneal/releases/tag/anneal-v${finalAttrs.version}";
    license = with lib.licenses; [
      bsd2
      asl20
      mit
    ];
    mainProgram = "cargo-anneal";
    platforms = [ "x86_64-linux" ];
  };
})
