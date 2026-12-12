{
  mkNixpkgs ? import ./mkNixpkgs.nix { },
}:
mkNixpkgs {
  rev = "bedf3967df353cfabda4a2a24d0ac2809e1dfc83";
  sha256 = "sha256-CW7jEBlxx+R+VUi42xWBHKKDV6UkJR7KJA7nvWPG4us=";
  version = "unstable-2026-12-10";
  branch = "staging-nixos";
}
