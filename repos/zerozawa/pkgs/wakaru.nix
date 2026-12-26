{
  lib,
  rustPlatform,
  fetchFromGitHub,
}:
rustPlatform.buildRustPackage rec {
  pname = "wakaru";
  version = "1.20.0";

  src = fetchFromGitHub {
    owner = "pionxzh";
    repo = "wakaru";
    rev = "v${version}";
    hash = "sha256-FT8N1+RKq5mdV2cnBkEQnd5U7+AkbbbLO2o5tnsjXL8=";
  };

  cargoHash = "sha256-zVh3A1Vc/7capr6sGb9dIkn2a/i2wZENrjVRHwFW/wY=";
  # Only the CLI; crates/wasm is a wasm32 cdylib we have no use for.
  cargoBuildFlags = [
    "-p"
    "wakaru-cli"
  ];
  doCheck = false;

  meta = with lib; {
    description = "Unpack. Unminify. Understand.";
    homepage = "https://github.com/pionxzh/wakaru";
    license = licenses.asl20;
    mainProgram = "wakaru";
    platforms = platforms.unix;
  };
}
