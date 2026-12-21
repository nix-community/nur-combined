{ nu_scripts, fetchFromGitHub }:
nu_scripts.overrideAttrs (
  final: prev: {
    version = "0-unstable-2026-12-20";
    src = fetchFromGitHub {
      owner = "nushell";
      repo = "nu_scripts";
      rev = "367e114365477be1a6f14f4b3f5dba5ba25a5268";
      hash = "sha256-w6rfwdNc1cmUJKC6+e75UutD4lXc9c3u5xW5i9M4vVE=";
    };
  }
)
