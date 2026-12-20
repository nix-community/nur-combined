# UniRate NUR repository: https://github.com/UniRate-API/nur-packages
# Packages for the UniRate currency exchange rate API (https://unirateapi.com).
{ pkgs ? import <nixpkgs> { } }:

{
  unirate-cli = pkgs.callPackage ./pkgs/unirate-cli { };
}
