{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  libgit2,
  sqlite,
  git,
}:
rustPlatform.buildRustPackage rec {
  pname = "plannotator-tui";
  version = "0.24.0";

  src = fetchFromGitHub {
    owner = "plannotator";
    repo = "plannotator-tui";
    rev = "d2bf9cbcab94deb37fb919ba808b13d592c9cf5b";
    hash = "sha256-im9F1VbgUOmzqq4xa7Jcw23Ulb4fdtaDXx7o8YUqEsg=";
  };

  cargoHash = "sha256-W8QDmNy0x18rgHEbfQkTzdURy2DulItaHWJ+vf5Znss=";
  cargoBuildFlags = [
    "-p"
    "plannotator-tui"
  ];

  nativeBuildInputs = [
    pkg-config
    git
  ];

  doCheck = false;
  buildInputs = [
    libgit2
    sqlite
  ];

  preBuild = ''
    unset LIBGIT2_NO_VENDOR
  '';

  postInstall = ''
    mv $out/bin/plannotator-tui $out/bin/plannotator-tui.exe
  '';

  meta = {
    description = "Terminal UI for reviewing and annotating plans, documents, and code changes";
    homepage = "https://github.com/plannotator/plannotator-tui";
    license = lib.licenses.mit;
    mainProgram = "plannotator-tui.exe";
    platforms = lib.platforms.linux;
  };
}
