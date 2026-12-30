{ config, lib, ... }:

let
  inherit (config) host;
  inherit (config.users) groups;
  inherit (lib) mkOption;
  inherit (lib.types) str;
  inherit (import ../library/utilities.lib.nix { inherit lib; }) hour;

  identity = import ../library/identity.lib.nix { inherit lib; };
in
{
  options.host.name = mkOption { type = str; };

  config = {
    networking.networkmanager.enable = true;

    # Identity
    networking.hostName = host.name;
    networking.domain = "home.arpa";
    networking.networkmanager.wifi.macAddress = "stable" /* hashed */;

    # DNS
    services.resolved.settings.Resolve = {
      DNSSEC = false;
      StaleRetentionSec = 1 * hour;
    };

    # Firewall
    networking.nftables.enable = true;

    # Permissions
    users.users.${identity.username}.extraGroups = [ groups.networkmanager.name ];

    # Work around NixOS/nixpkgs#180175
    # TODO: Is this related to WireGuard? Or maybe virtualization?
    systemd.services.NetworkManager-wait-online.enable = lib.mkForce false;
    systemd.services.systemd-networkd-wait-online.enable = lib.mkForce false;
  };
}
