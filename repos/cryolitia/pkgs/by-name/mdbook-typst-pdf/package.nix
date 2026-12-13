{
  lib,
  rustPlatform,
  fetchFromGitHub,
  stdenv,
  oniguruma,
  openssl,
  pkg-config,
}:
rustPlatform.buildRustPackage rec {
  pname = "mdbook-typst-pdf";
  version = "0.8.0";

  src = fetchFromGitHub {
    owner = "KaiserY";
    repo = "mdbook-typst-pdf";
    rev = "v${version}";
    hash = "sha256-VgzmYOxPMT2b/IqIKdpt+eai8rcKqDCj7y4jdby3gfM=";
  };

  buildInputs = [
    oniguruma
    openssl
  ];

  nativeBuildInputs = [
    pkg-config
  ];

  OPENSSL_NO_VENDOR = 1;

  cargoHash = "sha256-1gVeohJT4b8BJbOwJfRR7eMvAcOzAywjTcETg1pzkIo=";

  meta = with lib; {
    description = "将 mdBook 转换为 PDF。";
    homepage = "https://github.com/KaiserY/mdbook-typst-pdf";
    license = licenses.asl20;
    maintainers = with maintainers; [ Cryolitia ];
    broken = stdenv.buildPlatform != stdenv.hostPlatform;
  };
}
