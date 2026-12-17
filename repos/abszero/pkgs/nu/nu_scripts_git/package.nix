{ nu_scripts, fetchFromGitHub }:
nu_scripts.overrideAttrs (
  final: prev: {
    version = "0-unstable-2026-12-17";
    src = fetchFromGitHub {
      owner = "nushell";
      repo = "nu_scripts";
      rev = "f65bc2b910f90728652a5c335f001b167f97763b";
      hash = "sha256-AIRgZopC0I0AsIaM6exP5+bRCscXgOCCxdrVxQGUGN0=";
    };
  }
)
