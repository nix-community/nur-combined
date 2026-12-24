{ nu_scripts, fetchFromGitHub }:
nu_scripts.overrideAttrs (
  final: prev: {
    version = "0-unstable-2026-12-24";
    src = fetchFromGitHub {
      owner = "nushell";
      repo = "nu_scripts";
      rev = "815617c113793749a52cd30fcb859932d71aa163";
      hash = "sha256-WVXh0bN2N5okiUcNpcjj1GNxErZ9IUbgJkGfnqH1fvw=";
    };
  }
)
