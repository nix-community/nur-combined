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
  version = "1.9.0";

  src = fetchFromGitHub {
    owner = "immanuwell";
    repo = "dockerfile-roast";
    tag = finalAttrs.version;
    hash = "sha256-ff6+hn7/sjo2ojK8wa5hHXUlLLmPxYUMSM+N1BntwB4=";
  };

  cargoHash = "sha256-wUJRXpzJ0x/Os8sMS+7+4PiDeIdvxb1xLUNWd77DjVw=";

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
