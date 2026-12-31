{ nu_scripts, fetchFromGitHub }:
nu_scripts.overrideAttrs (
  final: prev: {
    version = "0-unstable-2026-12-31";
    src = fetchFromGitHub {
      owner = "nushell";
      repo = "nu_scripts";
      rev = "11bc9b05eb627a377b7f7fcc3a4555bac6a8fe00";
      hash = "sha256-fsaZMJWIWSuvWtgOrqSUPq3xZ8CBouwPJYZqRlXnUeg=";
    };
  }
)
