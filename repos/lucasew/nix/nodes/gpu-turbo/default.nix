{
  pkgs,
  global,
  self,
  ...
}:
let
  inherit (global) username;
in
{
  imports = [
    "${self.inputs.nixpkgs}/nixos/modules/virtualisation/google-compute-image.nix"

    ./nvidia.nix

    ../common
  ];

  nix.settings.min-free = 64 * 1024 * 1024; # trigger do gc mais baixo

  services.openssh.settings.X11Forwarding = true;

  swapDevices = [ { device = "/persist/swapfile"; } ];

  networking.hostName = "gpu-turbo";
  environment.systemPackages = with pkgs; [
    htop
    fastfetch
  ];
  networking.firewall = {
    enable = true;
    allowedTCPPortRanges = [
      {
        from = 6969;
        to = 6980;
      }
    ];
    allowedUDPPortRanges = [
      {
        from = 6969;
        to = 6980;
      }
    ];
    allowedTCPPorts = [
      # 22
      # 80 443
      # 59356
    ];
  };
  users.users = {
    ${username} = {
      description = "Ademir";
    };
  };

  cachix.enable = true;

  system.stateVersion = "20.03";
}
