{ fetchFromGitHub }:

{
  # Synthetic branch version for nix-update; the actual Delta version comes from releases.json at rev.
  version = "0.28.4-unstable-2026-12-11";
  src = fetchFromGitHub {
    owner = "zed-industries";
    repo = "delta-nix";
    rev = "f39962f81e6a5fb958f64d247d0f000cfe5ba482";
    hash = "sha256-zrbrmDB3it8uQqUUAAH+y4XVFbdyze0Je1t1+2UbFEI=";
  };
}
