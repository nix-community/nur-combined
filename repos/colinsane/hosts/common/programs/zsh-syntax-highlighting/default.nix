{ config, ... }:
let
  cfg = config.sane.programs.zsh-syntax-highlighting;
in
{
  sane.programs.zsh-syntax-highlighting = {
    sandbox.enable = false; # no executables, only $out/share
    fs.".config/zsh/rc.d/20-zsh-syntax-highlighting".symlink.target =
      "${cfg.package}/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh";
  };
}
