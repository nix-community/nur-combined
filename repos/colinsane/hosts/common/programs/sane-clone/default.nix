{ config, pkgs, ... }:
{
  # the idea of this script is to `cd` into a fresh clone...
  # but that's an ephemeral operation that would be lost when the sandbox closes.
  sane.programs.sane-clone = {
    packageUnwrapped =
      (pkgs.sane-clone.override {
        nix = config.sane.programs.nix.packageUnwrapped;
      }).overrideAttrs
        {
          dontCheckPackageConsistency = true;
        };
    sandbox.method = null; # TODO: sandbox
  };
}
