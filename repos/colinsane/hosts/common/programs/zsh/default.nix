# ZSH TIPS/DOCS:
# - <https://wiki.archlinux.org/title/Zsh#Tips_and_tricks>
#
# zsh files/init order
# - see `man zsh` => "STARTUP/SHUTDOWN FILES"
# - /etc/zshenv
# - $ZDOTDIR/.zshenv
# - if login shell:
#   - /etc/zprofile
#   - $ZDOTDIR/.zprofile
# - if interactive:
#   - /etc/zshrc
#     -> /etc/zinputrc
#   - $ZDOTDIR/.zshrc
# - if login (again):
#   - /etc/zlogin
#   - ZDOTDIR/.zlogin
# - at exit:
#   - $ZDOTDIR/.zlogout
#   - /etc/zlogout

{ config, lib, ... }:

let
  cfg = config.sane.programs.zsh;
in
{
  sane.programs.zsh = {
    configOption = lib.mkOption {
      default = { };
      type = lib.types.submodule {
        options.guiIntegrations = lib.mkOption {
          type = lib.types.bool;
          default = config.sane.programs.guiApps.enabled;
          description = ''
            integrate with things like VTE, so that windowing systems can show the PWD in the title.
            drags in gtk+3.
          '';
        };
      };
    };

    # XXX(2025-12-08): statically compiled zsh loads faster than glibc
    # packageUnwrapped = pkgs.pkgsStatic.zsh;

    suggestedPrograms = [
      # "nix-zsh-completions"
      "starship"
      "vte"
      "zsh-syntax-highlighting"
    ];

    sandbox.enable = false;
    persist.byStore.private = [
      # we don't need the full zsh dir -- just the history file --
      # but zsh will sometimes backup the history file and symlinking just the file messes things up
      ".local/share/zsh"
    ];

    persist.byStore.ephemeral = [
      # completion cache
      ".cache/zsh"
    ];

    fs.".config/zsh/.zshrc".symlink.target = ./zshrc.zsh;
    fs.".config/zsh/rc.d/10-sane.zsh".symlink.target = ./10-sane.zsh;
    fs.".config/zsh/rc.d/20-helpers.zsh".symlink.target = ./20-helpers.zsh;
    fs.".config/zsh/rc.d/20-keybinds.zsh".symlink.target = ./20-keybinds.zsh;
    fs.".config/zsh/rc.d/30-completion.zsh".symlink.target = ./30-completion.zsh;
  };

  # enable zsh completions
  # TODO(2026-12-30): re-enable /share/zsh linking, but it requires thought for how to sandbox well.
  # environment.pathsToLink = lib.mkIf cfg.enabled [ "/share/zsh" ];
  environment.etc.zshenv = lib.mkIf cfg.enabled {
    # TODO: find a way to have zsh take its rc file from a ~/.config directory by default,
    # until then we need to use the system-wide rc file to point it to the right place
    text = ''
      # load config from ~/.config/zsh/.zshrc
      ZDOTDIR=$HOME/.config/zsh
    '';
  };

  # programs.zsh = lib.mkIf cfg.enabled {
  #   enable = true;

  #   # .zshenv config:
  #   shellInit = ''
  #     ZDOTDIR=$HOME/.config/zsh
  #   '';

  #   # syntaxHighlighting.enable = true;
  #   # vteIntegration = cfg.config.guiIntegrations;
  # };

  # enable a command-not-found hook to show nix packages that might provide the binary typed.
  # programs.nix-index.enableZshIntegration = lib.mkIf cfg.enabled true;
  programs.command-not-found.enable = lib.mkIf cfg.enabled false;
}
