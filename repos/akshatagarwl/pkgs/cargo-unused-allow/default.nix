{
  lib,
  rustPlatform,
  fetchCrate,
}:
rustPlatform.buildRustPackage rec {
  pname = "cargo-unused-allow";
  version = "0.4.0";
  src = fetchCrate {
    inherit pname version;
    hash = "sha256-8u2Nfp0bVHcrVLC57YA6Z5J/3546010oxtR1dCdT+X8=";
  };
  cargoHash = "sha256-6TJnwjfXTUG2zqNSQ+QhnihLcKQEvGcRZXaQ08YhiS8=";
  # Upstream tests need network access or a rustup toolchain.
  doCheck = false;
  meta = {
    description = "Detect unused #[allow(...)] attributes in Rust projects";
    homepage = "https://github.com/lapla-cogito/cargo-unused-allow";
    license = lib.licenses.mit;
    maintainers = [lib.maintainers.akshatagarwl];
    mainProgram = "cargo-unused-allow";
  };
}
