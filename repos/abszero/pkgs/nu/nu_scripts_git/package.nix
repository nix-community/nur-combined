{ nu_scripts, fetchFromGitHub }:
nu_scripts.overrideAttrs (
  final: prev: {
    version = "0-unstable-2026-12-19";
    src = fetchFromGitHub {
      owner = "nushell";
      repo = "nu_scripts";
      rev = "ad870e29154953a033ef0e0de2c55203e108f805";
      hash = "sha256-xEEqhBov7tdpSvSbGeAyrSRRo7YHXll6Yp03f96weto=";
    };
  }
)
