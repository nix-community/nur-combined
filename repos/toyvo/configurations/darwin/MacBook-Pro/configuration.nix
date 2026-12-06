{
  ekaPkgs,
  homelab,
  inputs,
  pkgs,
  stablePkgs,
  system,
  unstablePkgs,
  ...
}:
{
  imports = [
    ../../../modules/os/nix.nix
    ../../../modules/os/security.nix
    ../../../modules/os/home-manager.nix
    ../../../modules/os/podman.nix
    ../../../modules/os/users/toyvo.nix
    ../../../modules/darwin/system.nix
    ../../../modules/darwin/bash.nix
    ../../../modules/darwin/homebrew.nix
    ../../../modules/darwin/keyboard.nix
    ../../../modules/darwin/terminfo.nix
    ../../../modules/darwin/touchid.nix
    ../../../modules/darwin/podman.nix
    ../../../modules/darwin/android.nix
    inputs.home-manager.darwinModules.default
    inputs.mac-app-util.darwinModules.default
    inputs.nix-index-database.darwinModules.nix-index
    inputs.nur.modules.darwin.default
    inputs.sops-nix.darwinModules.sops
  ];
  home-manager = {
    extraSpecialArgs = {
      inherit
        ekaPkgs
        inputs
        system
        homelab
        stablePkgs
        unstablePkgs
        ;
    };
    sharedModules = [
      ./home.nix
    ];
  };
  nixcfg = {
    nix.enable = true;
    security.enable = true;
    home-manager.enable = true;
    darwin.android.enable = true;
    darwin.touchid.enable = true;
    darwin.homebrew.enable = true;
    darwin.keyboard.enable = true;
    darwin.bash.enable = true;
    darwin.terminfo.enable = true;
    gui.enable = true;
    dev.enable = true;
  };
  nixcfg.users.toyvo.enable = true;
  environment.systemPackages = with pkgs; [
    openscad
    ollama
    prismlauncher
    packwiz
    vlc-bin
  ];
  homebrew.casks = [
    {
      name = "freecad";
    }
    {
      name = "kicad";
    }
    {
      name = "blender";
    }
    {
      name = "discord";
    }
    {
      name = "steam";
    }
    {
      name = "obs";
    }
    {
      name = "prusaslicer";
    }
    {
      name = "ollama-app";
    }
    {
      name = "syncthing-app";
    }
    {
      name = "irori-app/tap/irori";
      trusted = true;
    }
  ];
  homebrew.taps = [
    {
      name = "irori-app/tap";
      trusted = true;
    }
  ];
  homebrew.masApps = {
    "Yubico Authenticator" = 1497506650;
    "Wireguard" = 1451685025;
  };
  nix.linux-builder = {
    enable = true;
    package = unstablePkgs.darwin.linux-builder-vz;
    systems = [
      "aarch64-linux"
      "x86_64-linux"
    ];
  };
}
