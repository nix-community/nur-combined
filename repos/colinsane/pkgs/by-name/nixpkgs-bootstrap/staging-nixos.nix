{
  mkNixpkgs ? import ./mkNixpkgs.nix { },
}:
mkNixpkgs {
  rev = "ffa100009db302ee9e60a2e2ae82e1816af9f976";
  sha256 = "sha256-VnKeCJEhDwTc76lXF/Fei0+rL0vxhz0AjH0OeNaxAIM=";
  version = "unstable-2026-12-16";
  branch = "staging-nixos";
}
