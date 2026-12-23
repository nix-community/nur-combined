{ nu_scripts, fetchFromGitHub }:
nu_scripts.overrideAttrs (
  final: prev: {
    version = "0-unstable-2026-12-23";
    src = fetchFromGitHub {
      owner = "nushell";
      repo = "nu_scripts";
      rev = "bcc1b2328fb1fa20340951701c1fe9cf3f9e1c24";
      hash = "sha256-udLekSzDqpLr47eYoeY+Z2f02whBgNcgU8z6c0X8tCA=";
    };
  }
)
