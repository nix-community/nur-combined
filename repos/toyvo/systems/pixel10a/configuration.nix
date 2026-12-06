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
    ../../modules/os/security.nix
    ../../modules/nixos/netbird.nix
    inputs.home-manager.nixosModules.default
    inputs.nix-index-database.nixosModules.nix-index
    inputs.nixos-avf.nixosModules.avf
    inputs.nixos-unstable.nixosModules.notDetected
    inputs.nur.modules.nixos.default
    inputs.sops-nix.nixosModules.sops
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
    sharedModules = [ ./home.nix ];
  };
  avf.defaultUser = "toyvo";
  nixcfg.security.enable = true;
  # NetBird cloud (replaces manual WireGuard); home LAN via the router's
  # NetBird network route.
  nixcfg.netbird.enable = true;
  networking.hostName = "pixel10a";
  services = {
    openssh = {
      enable = true;
      settings.PasswordAuthentication = false;
    };
    resolved.settings.Resolve.DNSSEC = "false";
  };
  system.stateVersion = "26.11";
}
