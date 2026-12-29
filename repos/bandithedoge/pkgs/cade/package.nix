{
  fetchFromGitHub,
  lib,
  nix-update-script,
  rustPlatform,

  pkg-config,
  sqlite,
}:
rustPlatform.buildRustPackage {
  pname = "cade";
  version = "0.1.3-unstable-2026-12-23";
  src = fetchFromGitHub {
    owner = "manic-systems";
    repo = "cade";
    rev = "52dfcdb496a54331feaf6bbd6d51a21a907a2d43";
    hash = "sha256-as1rWuUWazYZ3j2KMenybq2WhAbW8rTuloSJ7vIj8I0=";
  };

  cargoHash = "sha256-cVBfzcru/dl/3Q5T9eLmN43rNYIVz4cGolL03Qd9AgU=";

  nativeBuildInputs = [ pkg-config ];

  buildInputs = [ sqlite ];

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--version"
      "branch"
    ];
  };

  meta = {
    description = "Intelligent, cascading environment manager";
    homepage = "https://github.com/manic-systems/cade";
    license = lib.licenses.eupl12;
    platforms = lib.platforms.unix;
    mainProgram = "cade";
    maintainers = [ lib.maintainers.bandithedoge ];
  };
}
