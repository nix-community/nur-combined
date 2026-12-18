{ config, pkgs, ... }:
let
  cfg = config.sane.programs.vte;
in
{
  sane.programs.vte = {
    # sandbox.enable = false;  # no executables
    packageUnwrapped = pkgs.vte.override {
      withApp = false;
      gtkVersion = null;
    };
    sandbox.wrapperType = "inplace";
    fs.".config/zsh/rc.d/20-vte".symlink.target = "${cfg.package}/etc/profile.d/vte.sh";
  };
}
