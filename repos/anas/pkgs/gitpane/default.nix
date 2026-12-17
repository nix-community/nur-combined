{
  lib,
  fetchFromGitHub,
  rustPlatform,
  pkg-config,
  openssl,
  git,
  perl,
}:

let
  pname = "gitpane";
  version = "0.22.0";
in
rustPlatform.buildRustPackage rec {
  inherit pname version;

  src = fetchFromGitHub {
    owner = "affromero";
    repo = "gitpane";
    rev = "v${version}";
    hash = "sha256-NDb0csLyBCJD6JXSxBJJMjb3gkO6RFD/2Z4+QjcdqUs=";
  };

  patches = [
    ./0001-clean-disable-the-self-update-subcommand.patch
  ];

  cargoHash = "sha256-1Bjr4NIhtx0zjAnlSQhb8nOPVWwJQjeuCLZHYwp3ISw=";

  nativeBuildInputs = [
    pkg-config
    perl
  ];

  buildInputs = [
    git
    openssl
  ];

  # There is no tests
  doCheck = false;

  meta = {
    description = "Multi-repo Git workspace dashboard for the terminal";
    homepage = "https://github.com/affromero/gitpane";
    license = lib.licenses.mit;
    mainProgram = "gitpane";
    # maintainers = with lib.maintainers; [ anas ];
    platforms = lib.platforms.unix;
  };
}
