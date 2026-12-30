{
  mkNixpkgs ? import ./mkNixpkgs.nix { },
}:
mkNixpkgs {
  rev = "14ce82baefae6ea980883ed89b71719589a9dcc7";
  sha256 = "sha256-+y90ZNzAYBaikocIiN+fnzDMrqpgpDXtx7ZrhvZ2Xpc=";
  version = "unstable-2026-12-30";
  branch = "staging";
}
