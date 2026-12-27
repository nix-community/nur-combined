{
  stdenv,
  lib,
  pkg-config,
  meson,
  ninja,
  libsodium,
  utf8proc,
  cunit,
  fetchFromGitHub,
}:
stdenv.mkDerivation (_final: rec {
  pname = "bip39";
  version = "0.4.0";

  src = fetchFromGitHub {
    owner = "kugland";
    repo = "bip39";
    rev = "v${version}";
    hash = "sha256-iHHUSjSb6+L9v/r/UUEW10q/VNNcXrWoRfQP7n4J7mE=";
  };

  nativeBuildInputs = [
    pkg-config
    meson
    ninja
  ];
  buildInputs = [
    libsodium
    utf8proc
  ];
  checkInputs = [ cunit ];

  doCheck = true;

  meta = with lib; {
    description = "Generate BIP-0039 mnemonic phrases";
    homepage = "";
    license = licenses.mit;
    platforms = platforms.unix;
    maintainers = [ lib.maintainers.kugland ];
    mainProgram = "bip39";
  };
})
