{ nu_scripts, fetchFromGitHub }:
nu_scripts.overrideAttrs (
  final: prev: {
    version = "0-unstable-2026-12-18";
    src = fetchFromGitHub {
      owner = "nushell";
      repo = "nu_scripts";
      rev = "f22ab4658306e4838de629f4427e3e38397cc583";
      hash = "sha256-iMzwtOjdy4hH5GrUlfICbqdVHNG6PgFfKkZf+dGDuJQ=";
    };
  }
)
