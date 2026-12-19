{ nu_scripts, fetchFromGitHub }:
nu_scripts.overrideAttrs (
  final: prev: {
    version = "0-unstable-2026-12-19";
    src = fetchFromGitHub {
      owner = "nushell";
      repo = "nu_scripts";
      rev = "c91cf8985407322a4bab59114471b475360246c8";
      hash = "sha256-4XGiXQd0+3vgA3b4EqOqBqNE9lBUT8YUTKXGJaqVOwo=";
    };
  }
)
