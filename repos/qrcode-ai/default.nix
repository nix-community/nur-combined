# The entry the Nix User Repository reads: one attribute for each package.
{
  pkgs ? import <nixpkgs> { },
}:

{
  qrcode-barcode-scanner = pkgs.callPackage ./pkgs/qrcode-barcode-scanner/package.nix { };
}
