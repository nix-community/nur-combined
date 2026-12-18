{ nu_scripts, fetchFromGitHub }:
nu_scripts.overrideAttrs (
  final: prev: {
    version = "0-unstable-2026-12-18";
    src = fetchFromGitHub {
      owner = "nushell";
      repo = "nu_scripts";
      rev = "41dbf2ae3a624f933241b22183a74efcad19d5b4";
      hash = "sha256-elD1N5ZnozHUJ2hir+X9tqgv5QsbtkbLDG6IcXygXiY=";
    };
  }
)
