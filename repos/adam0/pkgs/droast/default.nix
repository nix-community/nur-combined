{
  # keep-sorted start
  fetchFromGitHub,
  git,
  lib,
  rustPlatform,
  # keep-sorted end
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "droast";
  version = "1.8.0";

  src = fetchFromGitHub {
    owner = "immanuwell";
    repo = "dockerfile-roast";
    tag = finalAttrs.version;
    hash = "sha256-9vk3GM/mPt79+gytKIZczQC6LqhDYWwSAIHBGIrBv3g=";
  };

  cargoHash = "sha256-tPLeZwban3tCw8XeBItpWjoavTA4vprY9vnaDjG25VA=";

  # Discovery tests expect .gitignore rules, which the ignore crate applies only
  # inside a Git repository.
  nativeCheckInputs = [git];
  preCheck = ''
    git init --quiet
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    $out/bin/droast --version | grep -F ${finalAttrs.version}
    runHook postInstallCheck
  '';

  meta = {
    # keep-sorted start
    description = "Dockerfile linter with opinionated, roasting messages";
    homepage = "https://github.com/immanuwell/dockerfile-roast";
    license = lib.licenses.mit;
    mainProgram = "droast";
    # keep-sorted end
  };
})
