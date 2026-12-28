{ config, pkgs, ... }:
{
  mods.sing-box = {
    enable = true;
    subscription = {
      secret = "sub1";
      interval = "4h";
    };
    ovpn = {
      enable = true;
      secret = "ovpn";
    };
    tailscale = {
      enable = true;
      acceptRoutes = true;
    };
    dashboard.port = 9090;
    settings.inbounds = [
      {
        type = "tun";
        tag = "tun-in";
        interface_name = "sing-box";
        address = [
          "172.19.0.1/30"
          "fdfe:dcba:9876::1/126"
        ];
        auto_route = true;
        auto_redirect = true;
      }
      {
        type = "mixed";
        tag = "lan-in";
        listen = "0.0.0.0";
        listen_port = 8721;
      }
    ];
  };

  vaultix.secrets.wg = { };
  networking = {
    useDHCP = false;
    firewall.enable = false;
    wireless.iwd.enable = true;
    usePredictableInterfaceNames = false;
    networkmanager.enable = true;
    networkmanager.wifi.backend = "iwd";
    networkmanager.plugins = with pkgs; [
      networkmanager-openvpn
    ];
  };
  networking.wg-quick.interfaces = {
    wg-vpn = {
      autostart = false;
      address = [
        "172.20.0.3/32"
        "fd10:cafe::3/128"
      ];
      mtu = 1420;
      # table = "1145";
      peers = [
        {
          allowedIPs = [
            "0.0.0.0/0"
            "::/0"
          ];
          endpoint = "10.134.53.86:20243";
          persistentKeepalive = 25;
          publicKey = "4kUglMcTKTLJ0UgrSUoFDM39D0Csawh8qX02ryU9kXA=";
        }
      ];
      privateKeyFile = config.vaultix.secrets.wg.path;
      # postUp = ''
      #   ip rule add fwmark 0x800/0x800 table 1145
      #   ip -6 rule add fwmark 0x800/0x800 table 1145
      # '';
      # postDown = ''
      #   ip rule del fwmark 0x800/0x800 table 1145
      #   ip -6 rule del fwmark 0x800/0x800 table 1145
      # '';
    };
  };
  services.zerotierone = {
    enable = true;
    joinNetworks = [ "0cccb752f79f6de5" ];
  };
  programs.openvpn3.enable = true;
  services.resolved.enable = true;
}
