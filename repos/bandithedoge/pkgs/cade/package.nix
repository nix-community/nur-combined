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
  version = "0.1.3-unstable-2026-12-02";
  src = fetchFromGitHub {
    owner = "manic-systems";
    repo = "cade";
    rev = "38ecbfb21331026f0be2bcec176b70de413f0cb1";
    hash = "sha256-+uyu2bUW7d7xU9Q057geAi5yemTn0iv5cz+oYNysadY=";
  };

  cargoHash = "sha256-xut2OmL0xPkRUOIHYomb/0k433FFJKESbx7W8XTbGn0=";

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
