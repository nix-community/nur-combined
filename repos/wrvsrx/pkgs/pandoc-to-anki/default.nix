{
  rustPlatform,
  protobuf,
  pkg-config,
  sqlite,
  zstd,
  fetchFromGitHub,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "pandoc-to-anki";
  version = "0.3.0";
  src = fetchFromGitHub {
    owner = "wrvsrx";
    repo = "pandoc-to-anki";
    tag = finalAttrs.version;
    fetchSubmodules = true;
    hash = "sha256-38RMtdeZpjsSZQpyAIL9E2nHSJfszik6RrBfM+Qrlv4=";
  };
  nativeBuildInputs = [
    protobuf
    pkg-config
  ];
  buildInputs = [
    sqlite
    zstd
  ];
  # Cargo 1.100+ changed OUT_DIR nesting (build/<pkg>/<hash>/out), breaking
  # anki_proto_gen's default OUT_DIR/../../anki_descriptors.bin fallback.
  preBuild = ''
    mkdir -p "$PWD/target"
    export DESCRIPTORS_BIN="$PWD/target/anki_descriptors.bin"
  '';
  cargoHash = "sha256-K3t4N5hnZ9rBAEfaqdR5n3MlPYcra34tZn0Yiu8uSVs=";
})
