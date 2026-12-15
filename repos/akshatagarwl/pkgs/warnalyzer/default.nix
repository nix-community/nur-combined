{
  lib,
  rustPlatform,
  fetchCrate,
}:
rustPlatform.buildRustPackage rec {
  pname = "warnalyzer";
  version = "0.2.0";
  src = fetchCrate {
    inherit pname version;
    hash = "sha256-JplYoD4AdSlFKl4PZc5ujM15C0rkvWDaDdmsK4A1+sU=";
  };
  cargoHash = "sha256-xRs8XjMRCvZ7aGQayEIb9XE3X2wMl/gOwPrHfXdh+5s=";
  # Upstream tests need network access or a rustup toolchain.
  doCheck = false;
  meta = {
    description = "Show unused code across a multi-crate Rust project";
    homepage = "https://github.com/est31/warnalyzer";
    license = with lib.licenses; [mit asl20];
    maintainers = [lib.maintainers.akshatagarwl];
    mainProgram = "warnalyzer";
  };
}
