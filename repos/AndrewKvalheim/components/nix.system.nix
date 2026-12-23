{ config, lib, options, pkgs, ... }:

let
  inherit (config) host;
  inherit (config.programs) ccache;
  inherit (lib) escapeShellArg getExe makeBinPath mkForce mkIf subtractLists;

  defaultSystemFeatures = (options.nix.settings.type.getSubOptions [ ]).system-features.default;
in
{
  # Daemon
  nix.daemonCPUSchedPolicy = "batch";
  nix.daemonIOSchedClass = "idle";

  # Permissions
  nix.settings.allowed-users = [ "@wheel" ];
  nix.settings.trusted-users = [ "@wheel" ];

  # Storage
  nix.settings.auto-optimise-store = true;
  nix.settings.keep-outputs = true; # Recommended by nix-direnv
  nix.settings.keep-derivations = true; # Recommended by nix-direnv
  nix.gc = { automatic = true; options = "--delete-older-than 7d"; };
  systemd.services.nix-gc = {
    unitConfig.ConditionACPower = true;
    serviceConfig = { Nice = 10; IOSchedulingClass = "idle"; };
  };

  # Binary cache
  nix.settings.trusted-public-keys = [
    "satellite:1IPrFEVB4K6/5Tokjv7lgvlxtxY2ZvL0t9Iy6ts5W4c="
    "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
  ];
  nix.settings.substituters = [
    "ssh://nix-ssh@satellite?compress=true"
    "https://nix-community.cachix.org"
  ];
  nix.settings.fallback = true;

  # Compile cache
  programs.ccache.enable = true;
  nix.settings.extra-sandbox-paths = [ ccache.cacheDir ];

  # Distributed build
  nix.settings.system-features = mkIf (! host.features.big)
    (mkForce (subtractLists [ "big-parallel" ] defaultSystemFeatures));
  nix.distributedBuilds = true;
  nix.settings.builders-use-substitutes = true;
  nix.buildMachines = [{
    hostName = "satellite";
    sshUser = "nix-ssh";
    system = "x86_64-linux";
    supportedFeatures = [ "big-parallel" "kvm" "nixos-test" ];
  }];

  # Channels
  security.sudo.allowedCommands = [ "/run/current-system/sw/bin/nix-channel --update" ];

  # Validation
  systemd.enableStrictShellChecks = true;

  # Diff after rebuild (pending NixOS/nixpkgs#208902)
  system.activationScripts.diff = ''
    PATH="${makeBinPath [ pkgs.nix ]}" \
      ${getExe pkgs.nvd} diff '/run/current-system' "$systemConfig"
  '';

  # Escape hatch
  programs.nix-ld.enable = true;

  nixpkgs.overlays = [
    # Custom packages
    (import ../packages.nix)

    # Build cache
    (_: prev: {
      ccacheWrapper = prev.ccacheWrapper.override {
        extraConfig = ''
          export CCACHE_COMPRESS='1'
          export CCACHE_DIR=${escapeShellArg ccache.cacheDir}
          export CCACHE_FILECLONE='1'
          export CCACHE_SLOPPINESS='random_seed'
          export CCACHE_UMASK='007'
        '';
      };
    })
  ];
}

