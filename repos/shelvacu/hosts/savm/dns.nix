{ config, pkgs, ... }:
let
  zone = "savm.shelvacu.com";
  v4 = config.vacuvmGuest.publicIp;
  v6 = config.vacuvmGuest.ipv6;
  seed = pkgs.writeText "${zone}.zone" ''
    $ORIGIN ${zone}.
    $TTL 300
    @ SOA ns-savm.shelvacu.com. hostmaster.shelvacu.com. 1 3600 600 1209600 300
    @ NS ns-savm.shelvacu.com.
    @ A ${v4}
    @ AAAA ${v6}
    * A ${v4}
    * AAAA ${v6}
  '';
in
{
  # the zone file is only seeded; agent edits it in place and runs `knotc zone-reload`
  systemd.tmpfiles.rules = [ "C /var/lib/knot/${zone}.zone 0664 knot knot - ${seed}" ];

  services.knot = {
    enable = true;
    settings = {
      server.listen = [
        "${v4}@53"
        "${v6}@53"
      ];
      template.default = {
        storage = "/var/lib/knot";
        # file is the source of truth; serial bumps automatically on reload
        zonefile-sync = -1;
        zonefile-load = "difference-no-serial";
        journal-content = "all";
        serial-policy = "unixtime";
      };
      zone.${zone}.file = "${zone}.zone";
    };
  };

  networking.firewall.allowedTCPPorts = [ 53 ];
  networking.firewall.allowedUDPPorts = [ 53 ];
}
