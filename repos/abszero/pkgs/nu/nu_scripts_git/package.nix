{ nu_scripts, fetchFromGitHub }:
nu_scripts.overrideAttrs (
  final: prev: {
    version = "0-unstable-2026-12-22";
    src = fetchFromGitHub {
      owner = "nushell";
      repo = "nu_scripts";
      rev = "0eb1f4b0c098beb2119eb4aa8cde8cf57d07e371";
      hash = "sha256-kQspNbb2dqGJxMUJ/Hy+BEg5+DqRyEjjupqrGTdOrRQ=";
    };
  }
)
