{ callPackage, ... }:

# The same derivation as gt4-revisited, without a disc embedded at build time:
# gt4r is exposed as gt4-revisited-launcher and opens the image named on its
# command line.
callPackage ../gt4-revisited/package.nix {
  pname = "gt4-revisited-launcher";
  withGame = false;
}
