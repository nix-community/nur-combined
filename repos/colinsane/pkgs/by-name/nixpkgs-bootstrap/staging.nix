{
  mkNixpkgs ? import ./mkNixpkgs.nix { },
}:
mkNixpkgs {
  rev = "80942dd337a5ffdaf8eee5304133f6095b7dbab5";
  sha256 = "sha256-Jm0mW4796O7EjPRQiyW52xUyXT0Ifwpwlt+5wrxjCRQ=";
  version = "unstable-2026-12-10";
  branch = "staging";
}
