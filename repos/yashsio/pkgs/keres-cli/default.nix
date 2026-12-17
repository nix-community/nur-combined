{
  lib,
  rustPlatform,
  fetchCrate,
}:

rustPlatform.buildRustPackage rec {
  pname = "keres-cli";
  version = "0.9.0";

  src = fetchCrate {
    inherit pname version;
    hash = "sha256-QTUSJUu80UsqhQ4GHv0RrzXzVvvCs/9P8qHYJvbB8BA=";
  };

  cargoHash = "sha256-7BL8I4QQeUOd+JIlqkuStmYB2yYZxhbnCe48RlNWRnE=";

  meta = {
    description = "Command-line interface for the Keres";
    homepage = "https://github.com/keres-rs/keres-cli";
    license = lib.licenses.asl20;
    mainProgram = "keres";
  };
}

