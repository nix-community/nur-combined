{
  mkNixpkgs ? import ./mkNixpkgs.nix { },
}:
mkNixpkgs {
  rev = "5f22a9c3ef4d59bc22adf0812afa7b6b2128ba6c";
  sha256 = "sha256-3Nl4ECJy8rY3WhOIfmq6X31tvQKwpTF1Qlss+Vs62Nc=";
  version = "unstable-2026-12-16";
  branch = "staging-next";
}
