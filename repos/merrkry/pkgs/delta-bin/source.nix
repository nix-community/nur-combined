{ fetchFromGitHub }:

{
  # Synthetic branch version for nix-update; the actual Delta version comes from releases.json at rev.
  version = "0.28.4-unstable-2026-12-07";
  src = fetchFromGitHub {
    owner = "zed-industries";
    repo = "delta-nix";
    rev = "6654b01abd6a461bef1901719d62bc546132004b";
    hash = "sha256-hiqQPso2/JxdpQ/dfhJiUj/RncJ5IREXA1w3QcF4d9k=";
  };
}
