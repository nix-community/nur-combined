{ config, pkgs, ... }:
{
  sane.programs.sane-reclaim-disk-space = {
    packageUnwrapped =
      (pkgs.sane-reclaim-disk-space.override {
        nix = config.sane.programs.nix.packageUnwrapped;
      }).overrideAttrs
        {
          dontCheckPackageConsistency = true;
        };
    sandbox.method = "bunpen";
    sandbox.extraPaths = [ "/nix/var/nix" ];
    sandbox.capabilities = [
      "dac_override" # some packages have files which aren't `w`
      "sys_admin" # for it to remount /nix/store
    ];
    sandbox.tryKeepUsers = true;
  };
}
