# model2vec_rs is a combination python + rs library.
# src layout:
#   python/
#     |- pyproject.toml  # Python builder entry point
#     |- Cargo.toml  # `model2vec-rs-python` rust project  --> depends on toplevel Cargo.toml
#     |- model2vec_rs/
#   Cargo.toml  # `model2vec-rs` rust project
#   src/
#     |- ... sources for `model2vec-rs` rust project
#
# so to build python bindings, checkout the whole directory,
# satisfy rust dependencies from python/Cargo.toml,
# satisfy python deps from python/pyproject.toml,
# point at python/pyproject.toml as the build entrypoint.
{
  # cargo,
  fetchFromGitHub,
  lib,
  nix-update-script,
  oniguruma,
  pkg-config,
  python3,
  # rustc,
  rustPlatform,
  stdenv,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "model2vec_rs";
  version = "0.6.0";

  src = fetchFromGitHub {
    owner = "MinishLab";
    repo = "model2vec-rs";
    tag = "v${finalAttrs.version}";
    hash = "sha256-a1EjkL0KtGt5cEDJoRbSzi0FrlEcvEWtf52euJpXRak=";
  };

  cargoDeps = rustPlatform.fetchCargoVendor {
    inherit (finalAttrs) cargoRoot src;
    hash = "sha256-xSM+EgmYwJBld7jjMzYrsHWN256D13C/250IW+Y0qQk=";
  };

  buildAndTestSubdir = "python"; # for pypaInstallHook
  cargoRoot = "python"; # for maturinBuildHook

  nativeBuildInputs = [
    # cargo
    pkg-config
    python3
    rustPlatform.cargoSetupHook
    rustPlatform.maturinBuildHook
    # rustc
    # python3.pkgs.pypaBuildHook
    python3.pkgs.pypaInstallHook
  ];

  buildInputs = [
    oniguruma
  ];

  propagatedBuildInputs = [
    python3.pkgs.numpy
  ];

  nativeCheckInputs = [
    python3.pkgs.pytestCheckHook
    python3.pkgs.pythonImportsCheckHook
  ];

  doCheck = true;

  pythonImportsCheck = [ "model2vec_rs" ];

  passthru = {
    pythonModule = python3;
    updateScript = nix-update-script { };
  };

  meta = {
    platforms = lib.platforms.linux;
  };
})
