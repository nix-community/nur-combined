{
  mkNixpkgs ? import ./mkNixpkgs.nix { },
}:
mkNixpkgs {
  rev = "d5712ce922fcdb9fb305d70ee23490cfb728aeb9";
  sha256 = "sha256-Zr0nAVKvuGbWQW7MopzEUXgkFR9KiYyNRRAbTD41VEk=";
  version = "unstable-2026-12-05";
  branch = "staging-nixos";
}
