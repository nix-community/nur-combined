{ fetchFromGitHub }:

{
  # Synthetic branch version for nix-update; the actual Delta version comes from releases.json at rev.
  version = "0.28.4-unstable-2026-12-16";
  src = fetchFromGitHub {
    owner = "zed-industries";
    repo = "delta-nix";
    rev = "3d22abbef93c7dd817f63eebaa26e52bcb172966";
    hash = "sha256-ehWvNiQ44R+CbzlmBSAJHYqdNKQYK2ACebPz0mieI7M=";
  };
}
