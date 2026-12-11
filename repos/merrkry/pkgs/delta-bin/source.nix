{ fetchFromGitHub }:

{
  # Synthetic branch version for nix-update; the actual Delta version comes from releases.json at rev.
  version = "0.28.4-unstable-2026-12-11";
  src = fetchFromGitHub {
    owner = "zed-industries";
    repo = "delta-nix";
    rev = "139fa78bf4d840c273ce6b7deb0f1e4c4f063b54";
    hash = "sha256-TWelI19JF7t130zCDTVHm4FxJskv9cxlqGI5tI4n7A4=";
  };
}
