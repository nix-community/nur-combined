{ nu_scripts, fetchFromGitHub }:
nu_scripts.overrideAttrs (
  final: prev: {
    version = "0-unstable-2026-12-19";
    src = fetchFromGitHub {
      owner = "nushell";
      repo = "nu_scripts";
      rev = "fcbb8c571467c6f5128cc18aed64fef10a5765af";
      hash = "sha256-/hUhD7GF3aBLRnrtwfVjX8USVznmNaloPbw6jWuEpCo=";
    };
  }
)
