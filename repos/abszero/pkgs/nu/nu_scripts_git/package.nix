{ nu_scripts, fetchFromGitHub }:
nu_scripts.overrideAttrs (
  final: prev: {
    version = "0-unstable-2026-12-26";
    src = fetchFromGitHub {
      owner = "nushell";
      repo = "nu_scripts";
      rev = "776b23264f34f38e234ffc07f707efbe303095f2";
      hash = "sha256-abEz+foczYreTb+EsrzJhO3pxZRHBANyTz8f+OhsPho=";
    };
  }
)
