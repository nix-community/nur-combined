{
  lib,
  rustPlatform,
  fetchFromGitHub,
  oniguruma,
  pkg-config,
}:

rustPlatform.buildRustPackage rec {
  pname = "leaf";
  version = "1.29.3";

  src = fetchFromGitHub {
    owner = "RivoLink";
    repo = "leaf";
    rev = version;
    hash = "sha256-/gV1jzY5fo0DzCCTD8MKb9U0CCUpSC1EsnmTKjJGZAE=";
  };

  cargoHash = "sha256-cxi+nM5dQ5gF5aKmbq+SO+pF7lBmypZaPw+tVmpYYMs=";

  nativeBuildInputs = [ pkg-config ];
  buildInputs = [ oniguruma ];
  doCheck = false;

  meta = {
    description = "Terminal Markdown previewer — GUI-like experience";
    homepage = "https://github.com/RivoLink/leaf";
    license = lib.licenses.mit;
    mainProgram = "leaf";
  };
}
