{
  lib,
  rustPlatform,
  fetchFromGitHub,
  versionCheckHook,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "rustok";
  version = "0.1.0";

  src = fetchFromGitHub {
    owner = "R1N-K0";
    repo = "rustok";
    tag = "v${finalAttrs.version}";
    hash = "sha256-k3ja+ErAnePGlyayOAqto/pHDfcXJKmXu0PlGmCgQy8=";
  };

  cargoHash = "sha256-T6BcL1dSlkBnm0yc5fELv1Cs2rDT8bxgF44IAwyr5xg=";

  # The installed command is `tok`; `rustok` was the name left on crates.io.
  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;

  meta = {
    description = "Fast OpenAI token counter for files, directories and stdin";
    homepage = "https://github.com/R1N-K0/rustok";
    changelog = "https://github.com/R1N-K0/rustok/releases/tag/v${finalAttrs.version}";
    license = with lib.licenses; [
      mit
      asl20
    ];
    maintainers = with lib.maintainers; [ nagy ];
    mainProgram = "tok";
  };
})
