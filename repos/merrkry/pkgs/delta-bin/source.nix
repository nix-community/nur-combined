{ fetchFromGitHub }:

{
  # Synthetic branch version for nix-update; the actual Delta version comes from releases.json at rev.
  version = "0.28.4-unstable-2026-12-04";
  src = fetchFromGitHub {
    owner = "zed-industries";
    repo = "delta-nix";
    rev = "1987ff8205c968594d51d27620ffebb344d587b8";
    hash = "sha256-kg4kKOrHmhgukL4wvfobHMtdbD0bactr71dLNRVWHnc=";
  };
}
