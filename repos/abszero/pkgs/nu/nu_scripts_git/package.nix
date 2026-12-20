{ nu_scripts, fetchFromGitHub }:
nu_scripts.overrideAttrs (
  final: prev: {
    version = "0-unstable-2026-12-20";
    src = fetchFromGitHub {
      owner = "nushell";
      repo = "nu_scripts";
      rev = "be170a3d8b2f158ae09d29af09908dcb8f9c4824";
      hash = "sha256-KUMf4L2IlIiVEzbT6QkrqNfIOLrKLpC1vIE9191ogcA=";
    };
  }
)
