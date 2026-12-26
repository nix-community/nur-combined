{
  lib,
  rustPlatform,
  fetchFromGitHub,
}:

rustPlatform.buildRustPackage rec {
  pname = "linky";
  version = "0.1.0";

  src = fetchFromGitHub {
    owner = "avycado13";
    repo = "linky";
    rev = "COMMIT_HASH";
    hash = lib.fakeHash;
  };

  cargoLock.lockFile = "${src}/Cargo.lock";

  # Needed if using sqlx::query! macros with a committed `.sqlx` offline cache
  SQLX_OFFLINE = true;
  # dont run tests
  doCheck = false;
  meta = {
    mainProgram = "linky";
    platforms = lib.platforms.unix;
  };
}
