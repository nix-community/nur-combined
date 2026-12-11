{ fetchFromGitHub }:

rec {
  version = "3.25.0";
  src = fetchFromGitHub {
    owner = "DeterminateSystems";
    repo = "nix-src";
    tag = "v${version}";
    hash = "sha256-wOjz0Pj4847bYtAUC7NIzunSeOuZKgnKdet33L1Zco4=";
  };
}
