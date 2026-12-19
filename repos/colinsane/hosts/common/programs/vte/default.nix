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
    # despite the extension, the file is explicitly zsh-compatible (see the ZSH_VERSION guard at its top)
    fs.".config/zsh/rc.d/20-vte.zsh".symlink.target = "${cfg.package}/etc/profile.d/vte.sh";
  };
}
