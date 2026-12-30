{ nu_scripts, fetchFromGitHub }:
nu_scripts.overrideAttrs (
  final: prev: {
    version = "0-unstable-2026-12-30";
    src = fetchFromGitHub {
      owner = "nushell";
      repo = "nu_scripts";
      rev = "3dd4b31eebaebf65bc82fb4885e8bcce7b98c9f1";
      hash = "sha256-yeiTbXlgEXvBq/e3iCffvggURPZQJpkT0QxOWtOfIPU=";
    };
  }
)
