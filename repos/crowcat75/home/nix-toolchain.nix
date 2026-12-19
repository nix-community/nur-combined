{
  config ? { },
  lib,
  pkgs,
  ...
}:
{
  imports = [ ./nem.nix ];

  programs = {
    nem.enable = lib.mkDefault true;
    nh.enable = lib.mkDefault true;
    nix-index = {
      enable = lib.mkDefault true;
      # Only one command-not-found handler can own these shell hooks.
      enableBashIntegration = lib.mkIf config.programs.command-not-found.enable (lib.mkDefault false);
      enableZshIntegration = lib.mkIf config.programs.command-not-found.enable (lib.mkDefault false);
    };
  };

  home.packages = with pkgs; [
    # Dependency and structure analysis
    nix-diff
    nix-inspect
    nix-tree
    nixoscope
    nix-du

    # Static analysis
    deadnix
    flake-checker

    # Security and secrets management
    vulnix
    age
    sops

    # Nix package development
    nix-init
    nixpkgs-review
  ];
}
