{
  mkNixpkgs ? import ./mkNixpkgs.nix { },
}:
mkNixpkgs {
  rev = "09bfa4ace5d5292aa6018f6ececc2a9b1a6c4272";
  sha256 = "sha256-V2M5yyY5Ck84qgQNnDmOYig7k7lJakqnALyo2ko8mWY=";
  version = "unstable-2026-12-24";
  branch = "staging";
}
