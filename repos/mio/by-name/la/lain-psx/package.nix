{ callPackage, ... }:
callPackage ../lain-psx-launcher/common.nix {
  pname = "lain-psx";
  withBuildTimeDiscs = true;
}
