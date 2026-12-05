{ fetchFromGitHub }:

rec {
  version = "3.24.5";
  src = fetchFromGitHub {
    owner = "DeterminateSystems";
    repo = "nix-src";
    tag = "v${version}";
    hash = "sha256-HB2kYCdgEQXPWHeJdBFsFGP/9HPs85H8c50cIILSI4E=";
  };
}
