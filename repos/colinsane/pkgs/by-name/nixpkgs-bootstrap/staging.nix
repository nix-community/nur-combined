{
  mkNixpkgs ? import ./mkNixpkgs.nix { },
}:
mkNixpkgs {
  rev = "9a15690ee013d076db1504980b9adaedb4c4fac9";
  sha256 = "sha256-gaBLJvj0+S0zT95x3iTbNcr/n6YBO3EcEx+HSRr5xpU=";
  version = "unstable-2026-12-16";
  branch = "staging";
}
