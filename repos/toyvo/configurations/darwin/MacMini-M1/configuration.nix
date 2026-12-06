{
  ekaPkgs,
  homelab,
  inputs,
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
    ../../../modules/darwin/ollama.nix
    ../../../modules/darwin/odysseus.nix
    inputs.home-manager.darwinModules.default
    inputs.mac-app-util.darwinModules.default
    inputs.nix-index-database.darwinModules.nix-index
    inputs.nur.modules.darwin.default
    inputs.sops-nix.darwinModules.sops
  ];
  nixcfg = {
    nix.enable = true;
    security.enable = true;
    home-manager.enable = true;
    darwin.touchid.enable = true;
    darwin.homebrew.enable = true;
    darwin.keyboard.enable = true;
    darwin.bash.enable = true;
    darwin.terminfo.enable = true;
    gui.enable = true;
    system.enable = true;
    dev.enable = true;
  };
  nixcfg.users.toyvo.enable = true;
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
  services = {
    ollama = {
      enable = true;
      host = "0.0.0.0";
      port = homelab.MacMini-M1.services.ollama.port;
      package = unstablePkgs.ollama;
    };
    odysseus = {
      enable = true;
      extraPythonPackages =
        ps: with ps; [
          hf-transfer
          rembg
          diffusers
        ];
      llamaCpp.enable = true;
      port = homelab.MacMini-M1.services.odysseus.port;
    };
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
