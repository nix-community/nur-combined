{
  perSystem = {pkgs, ...}: let
    inherit (pkgs) lib;
    inherit
      (lib)
      # keep-sorted start
      filterAttrs
      isDerivation
      # keep-sorted end
      ;

    legacy = import ../../default.nix {inherit pkgs;};
    packages = filterAttrs (_: isDerivation) legacy;
  in {
    legacyPackages = legacy;
    inherit packages;
  };
}
