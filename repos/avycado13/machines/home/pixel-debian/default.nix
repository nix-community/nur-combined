{ pkgs, ... }:
{
  home = {
    username = "avy";
    homeDirectory = "/home/avy";
    stateVersion = "26.05";
    packages = with pkgs; [
      curl
      file
      htop
      jq
      less
      openssh
      tree
      unzip
      wget
    ];
  };

  targets.genericLinux.enable = true;
  # This CLI-only profile does not need host GPU driver integration.
  targets.genericLinux.gpu.enable = false;
  # proot Debian has no systemd user session.
  systemd.user.enable = false;
  xdg.enable = true;

  programs = {
    home-manager.enable = true;
    bash.enable = true;
    zsh = {
      enable = true;
      autosuggestion.enable = true;
      syntaxHighlighting.enable = true;
    };
    git = {
      enable = true;
      settings = {
        user = {
          name = "avycado13";
          email = "108358183+avycado13@users.noreply.github.com";
        };
        init.defaultBranch = "main";
        push.autoSetupRemote = true;
      };
    };
    helix = {
      enable = true;
      defaultEditor = true;
    };
    bat.enable = true;
    eza.enable = true;
    fd.enable = true;
    fzf.enable = true;
    ripgrep.enable = true;
    starship.enable = true;
    zoxide.enable = true;
    direnv = {
      enable = true;
      nix-direnv.enable = true;
    };
  };
}
