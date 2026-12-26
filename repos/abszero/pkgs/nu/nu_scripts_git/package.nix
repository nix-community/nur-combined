{ nu_scripts, fetchFromGitHub }:
nu_scripts.overrideAttrs (
  final: prev: {
    version = "0-unstable-2026-12-26";
    src = fetchFromGitHub {
      owner = "nushell";
      repo = "nu_scripts";
      rev = "7abbe46bb9e5084344f387aa8bc9a48ecccd4204";
      hash = "sha256-4lTmmMy56Y7LDidrm7uwPD+rcUZfJDOzka0UB+8Swn8=";
    };
  }
)
