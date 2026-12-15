{ nu_scripts, fetchFromGitHub }:
nu_scripts.overrideAttrs (
  final: prev: {
    version = "0-unstable-2026-12-15";
    src = fetchFromGitHub {
      owner = "nushell";
      repo = "nu_scripts";
      rev = "d5c983427780414217323fbb97919083c6879e59";
      hash = "sha256-gyiC2fvCoKc4znGL4zShe1waT7vaavlS8nYDi1ZxOc0=";
    };
  }
)
