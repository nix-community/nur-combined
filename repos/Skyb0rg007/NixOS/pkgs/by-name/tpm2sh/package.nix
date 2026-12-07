{
  lib,
  fetchFromGitHub,
  rustPlatform,
  pkg-config,
  openssl,
  nix-update-script,
  versionCheckHook,
  installShellFiles,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "tpm2sh";
  version = "1.2.6";
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "jarkkojs";
    repo = "tpm2-library";
    tag = finalAttrs.version;
    hash = "sha256-rFsuX8NU69KGoiEwrnMQLWJmr9hjcOvdNkuMXpYfg0Y=";
  };

  cargoHash = "sha256-DxmFwu0dDzCc9ANXmV0v3d5zsePgln7uB77xobva7+Y=";

  nativeBuildInputs = [
    pkg-config
    installShellFiles
  ];

  buildInputs = [
    openssl
  ];

  buildFlags = [
    "--package=sh"
  ];

  postInstall = ''
    installManPage crates/sh/tpm2sh.1
  '';

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;

  # Tests require a TPM
  doCheck = false;

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "CLI for accessing TPM 2.0 chips on Linux.";
    homepage = "https://github.com/jarkkojs/tpm2-library";
    mainProgram = "tpm2sh";
    license = lib.licenses.gpl3Plus;
    maintainers = [ lib.maintainers.skyesoss ];
    platforms = lib.platforms.linux;
  };
})
