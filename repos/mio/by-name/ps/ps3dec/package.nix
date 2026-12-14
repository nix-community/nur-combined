{
  lib,
  rustPlatform,
  fetchFromGitHub,
}:

rustPlatform.buildRustPackage rec {
  pname = "ps3dec";
  version = "3.0.0";

  src = fetchFromGitHub {
    owner = "Redrrx";
    repo = "ps3dec";
    rev = "v${version}";
    hash = "sha256-MiHLGkQRn/J8l2KTP/kRLREqOJhS+vUfZhWczMs6hmQ=";
  };

  cargoHash = "sha256-vvN1qnnkC1Aen5kTU5+UW2p9vkmLg8ST9Gfe+v8rWWo=";

  meta = {
    description = "PS3 ISO decryption tool (PS3Dec rewrite in Rust)";
    homepage = "https://github.com/Redrrx/ps3dec";
    license = lib.licenses.mit;
    mainProgram = "ps3dec";
    platforms = lib.platforms.unix;
  };
}
