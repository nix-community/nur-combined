{
  lib,
  stdenv,
  fetchFromGitHub,
  rustPlatform,
  pkg-config,
  curl,
  openssl,
  nix-update-script,
  nixosTests,
  versionCheckHook,
  installShellFiles,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "tpm2sh";
  version = "1.10.3";
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "puavo-org";
    repo = "tpm2-library";
    tag = finalAttrs.version;
    hash = "sha256-Az3bKLGnLLouCCkYxogQXWsmesFiGllZBhcffUoxR9I=";
  };

  cargoHash = "sha256-pI+nSdL81pkdfj/zM4fuDIe/J/VDiGP3NmHdz+yoxAk=";

  # The selftest's password helpers use /bin/cat, which the sandbox lacks.
  postPatch = ''
    substituteInPlace packages/tpm2sh/src/selftest/model.rs \
      --replace-fail /bin/cat "$(type -P cat)"
  '';

  nativeBuildInputs = [
    rustPlatform.bindgenHook
    pkg-config
    installShellFiles
  ];

  buildInputs = [
    curl
    openssl
  ];

  cargoBuildFlags = [
    "--package=tpm2sh"
    "--package=tpm2cd"
  ];

  postInstall = ''
    installManPage packages/tpm2sh/man/man1/tpm2sh.1
    installManPage packages/tpm2cd/man/man1/tpm2cd.1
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

  passthru = {
    tests.nixos = nixosTests.tpm2cd;
    updateScript = nix-update-script { };
  };

  meta = {
    description = "CLI for accessing TPM 2.0 chips on Linux.";
    homepage = "https://github.com/jarkkojs/tpm2-library";
    mainProgram = "tpm2sh";
    license = lib.licenses.gpl2Plus;
    maintainers = [ lib.maintainers.skyesoss ];
    platforms = lib.platforms.linux;
  };
})
