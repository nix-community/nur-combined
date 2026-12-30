{
  lib,
  stdenv,
  fetchFromGitHub,
  rustPlatform,
  pkg-config,
  curl,
  openssl,
  nix-update-script,
  versionCheckHook,
  installShellFiles,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "tpm2sh";
  version = "1.9.18";
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "jarkkojs";
    repo = "tpm2-library";
    tag = finalAttrs.version;
    hash = "sha256-liIxyoo5kVTGq9i09E0YOXYd9t1EhurfmPy8vU3UziE=";
  };

  cargoHash = "sha256-lnyP44f+CaGqhY4R5y0CrVh+OhAwZ/YneIMJFrDydzM=";

  nativeBuildInputs = [
    pkg-config
    installShellFiles
  ];

  buildInputs = [
    curl
    openssl
  ];

  cargoBuildFlags = [
    "--package=tpm2sh"
  ];

  postInstall = ''
    installManPage packages/tpm2sh/man/man1/tpm2sh.1
  '';

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;

  # Upstream's end-to-end tests run against a built-in software TPM, and are
  # gated behind a cargo feature that is left out of the installed binary.
  postCheck = ''
    cargo run --offline --release \
      --target ${stdenv.hostPlatform.rust.rustcTarget} \
      --package=tpm2sh --features=selftest \
      -- selftest --seed 0x1234
  '';

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "CLI for accessing TPM 2.0 chips on Linux.";
    homepage = "https://github.com/jarkkojs/tpm2-library";
    mainProgram = "tpm2sh";
    license = lib.licenses.gpl2Plus;
    maintainers = [ lib.maintainers.skyesoss ];
    platforms = lib.platforms.linux;
  };
})
