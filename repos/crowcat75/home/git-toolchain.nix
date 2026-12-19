{
  config ? { },
  lib,
  pkgs,
  ...
}:
{
  imports = [
    {
      options.crowcat.toolchains.git.enableForgitIntegration =
        lib.mkEnableOption "the forgit plugin in an enabled Zsh configuration";
    }
  ];

  home.packages = with pkgs; [
    # Git history and diff
    tig
    meld

    # Interactive Git operations
    zsh-forgit

    # Commit and branch management
    git-absorb
    git-trim
    git-quick-stats
    commitizen
  ];

  programs.delta.enable = lib.mkDefault true;

  programs.zsh =
    lib.mkIf (config.crowcat.toolchains.git.enableForgitIntegration && config.programs.zsh.enable)
      {
        sessionVariables.FORGIT_NO_ALIASES = lib.mkDefault "1";
        plugins = [
          {
            name = "forgit";
            src = pkgs.zsh-forgit;
            file = "share/zsh/zsh-forgit/forgit.plugin.zsh";
          }
        ];
      };
}
