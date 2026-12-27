{ nu_scripts, fetchFromGitHub }:
nu_scripts.overrideAttrs (
  final: prev: {
    version = "0-unstable-2026-12-27";
    src = fetchFromGitHub {
      owner = "nushell";
      repo = "nu_scripts";
      rev = "c625ea8c08598154ed0e18d690acb41daee15428";
      hash = "sha256-+dZ0ILCkhvGKJdKjsm9YUrsmgItHDdhzmzQPvS5w6n4=";
    };
  }
)
