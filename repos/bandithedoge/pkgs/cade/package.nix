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
  version = "0.1.3-unstable-2026-12-30";
  src = fetchFromGitHub {
    owner = "manic-systems";
    repo = "cade";
    rev = "044c577856766119f266118740c8f545c3b5b10a";
    hash = "sha256-7ttyzaBwOWb/bwhiDzga0zPE8xpfKUZtOHr4ryxmPZk=";
  };

  cargoHash = "sha256-2mtL5MRDpuNz1y4AiClzM6UQKt/oa/hZQQlnl683z6k=";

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
