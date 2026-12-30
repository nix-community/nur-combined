{
  flake.modules.nixos.samba =
    { lib, pkgs, ... }:
    {
      services.samba = {
        enable = true;
        openFirewall = true;
        package = pkgs.samba.override { enableMDNS = true; };
        settings = {
          global = {
            "workgroup" = "WORKGROUP";
            "server string" = "smbnix";
            "netbios name" = "smbnix";
            "security" = "user";
            "hosts allow" = "192.168.1. 192.168.0. 127.0.0.1 localhost 10.0.";
            "hosts deny" = "0.0.0.0/0";
            "guest account" = "nobody";
            "map to guest" = "bad user";
            "multicast dns register" = "Yes";
          };
          "public" = {
            "path" = "/pool0/storage/public";
            "browseable" = "yes";
            "read only" = "yes";
            "guest ok" = "yes";
            "create mask" = "0644";
            "directory mask" = "0755";
            "force user" = "elen";
            "force group" = "users";
            "vfs objects" = "fruit streams_xattr";
            "fruit:metadata" = "stream";
            "fruit:resource" = "stream";
          };
          "private" = {
            "path" = "/pool0/storage/";
            "browseable" = "yes";
            "read only" = "no";
            "guest ok" = "no";
            "create mask" = "0644";
            "directory mask" = "0755";
            "force user" = "elen";
            "force group" = "root";
            "vfs objects" = "fruit streams_xattr";
            "fruit:metadata" = "stream";
            "fruit:resource" = "stream";
          };
        };
      };
      services.samba-wsdd = {
        enable = true;
        openFirewall = true;
      };
      services.avahi = {
        enable = true;
        openFirewall = true;
        nssmdns4 = true;
        publish = {
          enable = true;
          addresses = true;
          workstation = true;
          userServices = true;
        };
      };
      # eihort uses an immutable /etc; systemd cannot create /etc/avahi/services.
      systemd.services.avahi-daemon.serviceConfig.ConfigurationDirectory = lib.mkForce null;
      # Avahi owns mDNS on this host; keep systemd-resolved from also binding 5353.
      services.resolved.settings.Resolve.MulticastDNS = lib.mkForce "false";
    };
}
