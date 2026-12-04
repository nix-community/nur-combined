{ pkgs, ... }:
pkgs.callPackage ../llpe/package.nix {
  llvmPackages = pkgs.llvmPackages_22;
}
