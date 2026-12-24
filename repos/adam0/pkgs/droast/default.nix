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
  version = "1.10.0";

  src = fetchFromGitHub {
    owner = "immanuwell";
    repo = "dockerfile-roast";
    tag = finalAttrs.version;
    hash = "sha256-F7shy2oobUCyHyFgS6Q98eY82ITNyMYWXAoiMyfvtuE=";
  };

  cargoHash = "sha256-GmqaHbP/C+aKe1pZfCcIuoSWB54Vd47htojJ6ozf828=";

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
