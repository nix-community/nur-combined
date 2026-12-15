{
  lib,
  rustPlatform,
  fetchCrate,
}:
rustPlatform.buildRustPackage rec {
  pname = "cargo-workspace-unused-pub";
  version = "0.1.0";
  src = fetchCrate {
    inherit pname version;
    hash = "sha256-T0neI46w2u4hD1QvpF/qsCt8oH2bdyck8s9iNKMikCE=";
  };
  cargoHash = "sha256-FsvNvZ6RlASEhf1N6W3ogd45P6NBQF8EurkWCK/56Ow=";
  # Upstream tests need network access or a rustup toolchain.
  doCheck = false;
  meta = {
    description = "Detect unused pub items in a Rust workspace";
    homepage = "https://github.com/cpg314/cargo-workspace-unused-pub";
    license = with lib.licenses; [mit asl20];
    maintainers = [lib.maintainers.akshatagarwl];
    mainProgram = "cargo-workspace-unused-pub";
  };
}
