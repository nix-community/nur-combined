{ nu_scripts, fetchFromGitHub }:
nu_scripts.overrideAttrs (
  final: prev: {
    version = "0-unstable-2026-12-22";
    src = fetchFromGitHub {
      owner = "nushell";
      repo = "nu_scripts";
      rev = "0f58e75ff4d90c2c474049534450319472f887cd";
      hash = "sha256-oxt1U1QE0H9YlgzZ2m0cvXY9tFzpexyUGVyDo9sHxhU=";
    };
  }
)
