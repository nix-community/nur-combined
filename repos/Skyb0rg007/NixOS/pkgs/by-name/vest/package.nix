{
  lib,
  rustPlatform,
  fetchFromGitHub,
  nix-update-script,
  versionCheckHook,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "vest";
  version = "0.2.4";
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "secure-foundations";
    repo = "vest";
    tag = "vest-v${finalAttrs.version}";
    hash = "sha256-ZsWCqg3XU0Yyi8v18zefV+EFG4M4q4+UBM+1PGUZMws=";
  };

  cargoHash = "sha256-Sk/2E91KsUJmff2JKdZdQLBRZOb4xNzTyROCvSbBkFc=";

  # The test crates are not default members
  cargoTestFlags = [ "--workspace" ];

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;

  passthru.updateScript = nix-update-script {
    extraArgs = [ "--version-regex=^vest-v([0-9.]+)$" ];
  };

  meta = {
    description = "High-assurance Rust-based parsing and serialization";
    homepage = "https://github.com/secure-foundations/vest";
    license = lib.licenses.mit;
    maintainers = [ lib.maintainers.skyesoss ];
    mainProgram = "vest";
  };
})
