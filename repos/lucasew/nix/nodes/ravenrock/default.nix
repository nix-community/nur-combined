{
  pkgs,
  global,
  ...
}:
let
  inherit (global) username;
in
{
  imports = [
    ./hardware-configuration.nix
    ./nomad.nix

    ../common
  ];

  nix.settings.min-free = 5 * 1024 * 1024 * 1024;

  services.openssh.settings.X11Forwarding = true;
  services.qemuGuest.enable = true;
  services.resolved.enable = true;
  programs.nix-ld.enable = true;
  services.smartd.enable = false;

  networking.hostName = "ravenrock";

  # Exit node do tailnet: o Tailscale exige IP forwarding IPv4 e IPv6.
  # "server" liga net.ipv4.conf.all.forwarding e net.ipv6.conf.all.forwarding.
  # O --advertise-exit-node não está nesta config; ficou no estado do Tailscale.
  services.tailscale.useRoutingFeatures = "server";

  # Hostinger KVM: static IP on the virtio NIC (eth0 under their netplan,
  # ens18 under NixOS predictable naming).
  networking.useDHCP = false;
  networking.interfaces.ens18 = {
    ipv4.addresses = [
      {
        address = "31.97.160.97";
        prefixLength = 24;
      }
    ];
    ipv6.addresses = [
      {
        address = "2a02:4780:14:40c3::1";
        prefixLength = 48;
      }
    ];
  };
  networking.defaultGateway = {
    address = "31.97.160.254";
    interface = "ens18";
  };
  networking.defaultGateway6 = {
    address = "2a02:4780:14::1";
    interface = "ens18";
  };
  networking.nameservers = [
    "45.143.83.10"
    "1.1.1.1"
    "8.8.4.4"
  ];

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
  # Let Docker handle hairpin traffic to published ports with NAT instead of
  # docker-proxy, so local containers don't hit the host input firewall.
  virtualisation.docker.daemon.settings.userland-proxy = false;
  users.groups.lucasew.gid = 1001;
  users.users = {
    ${username} = {
      description = "Ademir";
      uid = 1001;
      group = "lucasew";
    };
  };

  boot.loader.grub = {
    enable = true;
    device = "/dev/sda";
  };

  cachix.enable = true;

  system.stateVersion = "20.03";
}
