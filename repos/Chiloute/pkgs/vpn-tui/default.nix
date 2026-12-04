# Thin consumer of the upstream recipe (nix/package.nix, with its own pinned Bun).
# Only version + src hash are maintained here (nix-update).
{
  callPackage,
  fetchFromGitHub,
}: let
  version = "0.1.2";

  src = fetchFromGitHub {
    owner = "Chiloute";
    repo = "vpn-tui";
    rev = "v${version}";
    hash = "sha256-OGzGlZ/TutOIXTd0agIqr3mKLNnGRu1x3QZ6eUI0EDs=";
  };
in
  (callPackage "${src}/nix/package.nix" {}).overrideAttrs (old: {
    # expose the fetched pin (modules/default.nix and nix-update read it)
    passthru = old.passthru // {inherit src;};
  })
