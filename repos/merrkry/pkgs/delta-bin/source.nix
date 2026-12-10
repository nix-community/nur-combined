{ fetchFromGitHub }:

{
  # Synthetic branch version for nix-update; the actual Delta version comes from releases.json at rev.
  version = "0.28.4-unstable-2026-12-09";
  src = fetchFromGitHub {
    owner = "zed-industries";
    repo = "delta-nix";
    rev = "fd62d5bd409db75142d60c6539863dea3297af22";
    hash = "sha256-1fFOKacJErteYEwNwJ/3MM//Fn9Y6PsMv4jqcXziUIQ=";
  };
}
