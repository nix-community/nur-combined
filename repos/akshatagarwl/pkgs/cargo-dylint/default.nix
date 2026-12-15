{
  lib,
  rustPlatform,
  fetchCrate,
  pkg-config,
  libgit2,
  openssl,
}:
rustPlatform.buildRustPackage rec {
  pname = "cargo-dylint";
  version = "6.4.0";
  src = fetchCrate {
    inherit pname version;
    hash = "sha256-ZSQyGdBvhDTLam8b/B+LW5WuIog0T6kjUGAY3DpuLN4=";
  };
  cargoHash = "sha256-djxEyVPoFysY615fmXqTyN8AIPKx1oEMirEBsC9LoOw=";
  nativeBuildInputs = [pkg-config];
  buildInputs = [libgit2 openssl];
  # Fetch dylint_driver from crates.io at run time, as a `cargo install` would;
  # otherwise dylint's build script wants the driver from its source checkout.
  buildFeatures = ["dylint/__driver_from_crates_io"];
  # Upstream tests need network access or a rustup toolchain.
  doCheck = false;
  meta = {
    description = "Run Rust lints from dynamic libraries";
    homepage = "https://github.com/trailofbits/dylint";
    license = with lib.licenses; [mit asl20];
    maintainers = [lib.maintainers.akshatagarwl];
    mainProgram = "cargo-dylint";
  };
}
