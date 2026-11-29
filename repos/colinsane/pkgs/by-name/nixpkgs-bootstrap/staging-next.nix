{
  mkNixpkgs ? import ./mkNixpkgs.nix { },
}:
mkNixpkgs {
  rev = "4bfd54db6edec953d421b4d45c34635ef39e09e6";
  sha256 = "sha256-dWGDjjYTf48022O6ABGHb724GG7S3qDf/BiYEHSw5lU=";
  version = "unstable-2026-11-29";
  branch = "staging-next";
}
