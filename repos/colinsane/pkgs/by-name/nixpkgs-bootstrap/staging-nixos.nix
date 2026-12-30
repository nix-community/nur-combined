{
  mkNixpkgs ? import ./mkNixpkgs.nix { },
}:
mkNixpkgs {
  rev = "9ea209d0d3375614b7b440dda0d5ec7049ffa859";
  sha256 = "sha256-0ZxTASyRLoCdacDFhhSXS/SRwtPGp8XJ4rW/k+nWio4=";
  version = "unstable-2026-12-30";
  branch = "staging-nixos";
}
