{ nu_scripts, fetchFromGitHub }:
nu_scripts.overrideAttrs (
  final: prev: {
    version = "0-unstable-2026-12-28";
    src = fetchFromGitHub {
      owner = "nushell";
      repo = "nu_scripts";
      rev = "383a19d2a7b17b5e8ff73e35ab1422bdfc539fb6";
      hash = "sha256-COQm0qvZ4WkceO4WwO1nsIqAjzB/DygsyYmf0VFW3FY=";
    };
  }
)
