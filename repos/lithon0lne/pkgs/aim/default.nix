{
  lib,
  rustPlatform,
  fetchFromGitHub,
  perl,
  pkg-config,
  openssl,
  nix-update-script,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "aim";
  version = "1.9.0";
  src = fetchFromGitHub {
    owner = "mihaigalos";
    repo = "aim";
    tag = finalAttrs.version;
    hash = "sha256-Uv9WnN9rSFbk8g+HCsLV2IZSCnz1ti19cj59+BuT/eY=";
  };

  doCheck = false; # testing requires network

  nativeBuildInputs = [
    perl
    pkg-config
  ];
  buildInputs = [ openssl ];
  cargoHash = "sha256-MPZWb+O1SY/fqTRZZyM9n4ScnzLr0XFAU8a0plSO830=";

  passthru.updateScript = nix-update-script { };

  meta = {
    changelog = "https://github.com/mihaigalos/aim/releases/tag/${finalAttrs.version}";
    description = "Command line download/upload tool with resume";
    homepage = "https://github.com/mihaigalos/aim";
    license = lib.licenses.mit;
    mainProgram = "aim";
    platforms = with lib.platforms; linux ++ darwin;
  };
})
