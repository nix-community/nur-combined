{
  lib,
  rustPlatform,
  cacert,
  fetchFromGitHub,
  pkg-config,
  aws-lc,
  libgit2,
  libssh2,
  openssl,
  zlib,
  versionCheckHook,
  nix-update-script,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "feluda";
  version = "1.18.0";

  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "anistark";
    repo = "feluda";
    tag = "v${finalAttrs.version}";
    hash = "sha256-1QMAuKp9/sGVZgp1zm9i+XqFxa4axD87IrIRJwmRVN0=";
  };

  cargoHash = "sha256-yqhG4q9zFcB1V8HzwzmR/wR2GUztXni167YOOm8FO54=";

  nativeBuildInputs = [ pkg-config ];

  buildInputs = [
    aws-lc
    libgit2
    libssh2
    openssl
    zlib
  ];

  # reqwest client construction in tests needs a CA bundle.
  nativeCheckInputs = [ cacert ];

  env = {
    LIBGIT2_NO_VENDOR = 1;
    OPENSSL_NO_VENDOR = 1;
  };

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Detect license usage restrictions in your project";
    homepage = "https://github.com/anistark/feluda";
    changelog = "https://github.com/anistark/feluda/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ adda ];
    mainProgram = "feluda";
  };
})
