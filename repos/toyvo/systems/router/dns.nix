# Technitium DNS data (zones/records/forwarders) and the systemd units
# that consume it: configure-technitium, kea<->Technitium DHCP sync,
# Technitium exporter, network inventory, cert sync, and the
# cloudflare-dyndns ordering override. Extracted from configuration.nix;
# the zone data below is the feedstock for configure-technitium.
{
  config,
  homelab,
  lib,
  pkgs,
  ...
}:
let
  inherit (config.networking) hostName;
  ipv4NetworkPrefix = "10.1";
  ipv6NetworkPrefix = "fdcd:2022:1118";
  internalHosts = lib.pipe homelab [
    (lib.filterAttrs (_: host: host ? ip && lib.hasPrefix "${ipv4NetworkPrefix}.0." host.ip))
    (lib.mapAttrsToList (
      name: host: {
        inherit name;
        type = "A";
        value = host.ip;
        ttl = "300";
      }
    ))
  ];
  primaryZones = [
    "internal"
    "home.arpa"
  ];
  forwarderZones = [
    {
      zone = "diekvoss.com";
      protocol = "Tls";
      forwarder = "dns.quad9.net:853 (9.9.9.9)";
    }
    {
      zone = "diekvoss.net";
      protocol = "Tls";
      forwarder = "dns.quad9.net:853 (9.9.9.9)";
    }
    {
      zone = "toyvo.dev";
      protocol = "Tls";
      forwarder = "dns.quad9.net:853 (9.9.9.9)";
    }
  ];
  zoneRecords =
    lib.flatten (lib.map (zone: map (host: host // { inherit zone; }) internalHosts) primaryZones)
    ++ [
      {
        name = "cache";
        ttl = "300";
        type = "A";
        value = "10.1.0.1";
        zone = "toyvo.dev";
      }
      {
        name = "@";
        ttl = "300";
        type = "A";
        value = "10.1.0.1";
        zone = "toyvo.dev";
      }
      # AAAA counterparts of the A overrides above. Without these,
      # AAAA queries fall through the toyvo.dev forwarder zone to the
      # public Cloudflare records, so LAN clients get a public IPv6
      # (unreachable) alongside the LAN IPv4 and stall on fallback.
      # Router ULA keeps IPv6 LAN clients on the local edge proxy.
      {
        name = "cache";
        ttl = "300";
        type = "AAAA";
        value = "${ipv6NetworkPrefix}::1";
        zone = "toyvo.dev";
      }
      {
        name = "@";
        ttl = "300";
        type = "AAAA";
        value = "${ipv6NetworkPrefix}::1";
        zone = "toyvo.dev";
      }
      # Without a local HTTPS/SVCB override, queries for that record type
      # fall through the forwarder zone to the real public record (Cloudflare),
      # which advertises an ECH config for the Cloudflare edge. A client then
      # encrypts its ClientHello for Cloudflare's ECH key but sends it to the
      # local A-record target (this router's edge proxy), which can't decrypt it,
      # causing SSL_ERROR_INTERNAL_ERROR_ALERT. Override HTTPS locally too,
      # without an ech param, so it matches the local origin.
      {
        name = "cache";
        ttl = "300";
        type = "HTTPS";
        zone = "toyvo.dev";
        svcPriority = "1";
        svcTargetName = ".";
        svcParams = "alpn|h2";
      }
      {
        name = "@";
        ttl = "300";
        type = "HTTPS";
        zone = "toyvo.dev";
        svcPriority = "1";
        svcTargetName = ".";
        svcParams = "alpn|h2";
      }
      # Tangled spindle: same A/AAAA/HTTPS triplet pattern as git/cache
      # above (LAN edge at the router, no ECH param; public DNS via dyndns).
      # NOTE: no LAN override for knot.toyvo.dev (removed 2026-12-24):
      # the spindle's guest DNS proxy forwards via this resolver and
      # strips private-range answers, so the override's 10.1.0.1 made
      # knot.toyvo.dev unresolvable inside microVMs (clones failed).
      # LAN git-over-SSH uses the router IP directly via ssh config
      # HostName (modules/home/users/toyvo.nix); LAN https hairpins
      # via the public (proxied) records.
      {
        name = "spindle";
        ttl = "300";
        type = "A";
        value = "10.1.0.1";
        zone = "toyvo.dev";
      }
      {
        name = "spindle";
        ttl = "300";
        type = "AAAA";
        value = "${ipv6NetworkPrefix}::1";
        zone = "toyvo.dev";
      }
      {
        name = "spindle";
        ttl = "300";
        type = "HTTPS";
        zone = "toyvo.dev";
        svcPriority = "1";
        svcTargetName = ".";
        svcParams = "alpn|h2";
      }
    ];
  blocklistUrls = [
    "https://big.oisd.nl/domainswild2"
    "https://nsfw.oisd.nl/domainswild2"
    "https://raw.githubusercontent.com/StevenBlack/hosts/master/alternates/fakenews-gambling-porn/hosts"
  ];
  forwarders = [
    "dns.quad9.net:853 (9.9.9.9)"
    "dns.quad9.net:853 (149.112.112.112)"
  ];
  # JSON data files for configure-technitium (avoids env var quote mangling)
  zoneRecordsFile = pkgs.writeText "zone-records.json" (builtins.toJSON zoneRecords);
  forwarderZonesFile = pkgs.writeText "forwarder-zones.json" (builtins.toJSON forwarderZones);
  blocklistUrlsFile = pkgs.writeText "blocklist-urls.json" (builtins.toJSON blocklistUrls);
  forwardersFile = pkgs.writeText "forwarders.json" (builtins.toJSON forwarders);
in
{
  systemd.services.technitium-dns-server.serviceConfig.LogsDirectory = "technitium";
  # cloudflare-dyndns (nixpkgs) only orders After=network.target, so on
  # switches that restart networkd it fires with no route/DNS yet and
  # fails (and upstream deletes its IP cache on transient errors).
  # Wait for network-online and retry a few times; the 5-min timer is
  # the backstop. (network-online alone isn't proof of upstream:
  # wait-online succeeded 3 s before all IP-check services were still
  # unreachable on 2026-12-18 — hence the retry.)
  systemd.services.cloudflare-dyndns = {
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    serviceConfig = {
      Restart = "on-failure";
      RestartSec = "30s";
    };
  };
  # Prometheus exporter for Technitium stats + query-log threat scanning
  systemd.services.technitium-exporter = {
    description = "Technitium DNS Prometheus Exporter";
    after = [
      "network.target"
      "technitium-dns-server.service"
    ];
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "simple";
      User = "root";
      Group = "root";
      Environment = [
        "TECHNITIUM_URL=http://127.0.0.1:${toString homelab.${hostName}.services.technitium.port}"
        "EXPORTER_PORT=9187"
        "EXPORTER_ADDR=127.0.0.1"
        "TECHNITIUM_TOKEN_FILE=${config.services.secretspec.secrets.TECHNITIUM_API_KEY.path}"
      ];
      ExecStart = lib.getExe (pkgs.callPackage ../../pkgs/technitium-exporter { });
      Restart = "on-failure";
      RestartSec = "5s";
    };
  };
  # Periodic network device inventory (ARP + Kea + Technitium clients)
  systemd.services.network-inventory = {
    description = "Collect network device inventory";
    serviceConfig = {
      Type = "oneshot";
      User = "root";
      Group = "root";
      SupplementaryGroups = [ "systemd-journal" ];
      Environment = [
        "INVENTORY_OUTPUT=/var/lib/alloy/textfiles/network_inventory.prom"
        "KEA_LEASES=/var/lib/kea/dhcp4.leases"
        "TECHNITIUM_URL=http://127.0.0.1:${toString homelab.${hostName}.services.technitium.port}"
        "TECHNITIUM_TOKEN_FILE=${config.services.secretspec.secrets.TECHNITIUM_API_KEY.path}"
      ];
      ExecStartPre = "+${pkgs.coreutils}/bin/install -d -m 0755 -o root -g root /var/lib/alloy/textfiles";
      ExecStart = lib.getExe (pkgs.callPackage ../../pkgs/network-inventory { });
    };
  };
  systemd.timers.network-inventory = {
    description = "Periodic network device inventory";
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "2min";
      OnUnitActiveSec = "5min";
      Persistent = true;
    };
  };
  # Sync trusted-LAN Kea DHCP hostnames into Technitium (home.arpa)
  systemd.services.kea-technitium-ddns = {
    description = "Sync Kea DHCP hostnames to Technitium DNS";
    after = [
      "network.target"
      "technitium-dns-server.service"
    ];
    # After= alone doesn't pull Technitium into a timer-triggered
    # transaction (the 2026-12-18 switch race). ddns.ts also polls
    # for API readiness, since started != listening (Type=simple).
    wants = [ "technitium-dns-server.service" ];
    serviceConfig = {
      Type = "oneshot";
      User = "root";
      Group = "root";
      StateDirectory = "kea-technitium-ddns";
      Environment = [
        "KEA_SOCKET=/run/kea/kea-dhcp4.socket"
        "DNS_ZONE=home.arpa"
        "ALLOWED_SUBNETS=1"
        "GRACE_PERIOD_SEC=3600"
        "STATIC_NAMES_FILE=${pkgs.writeText "kea-ddns-static-names.json" (builtins.toJSON (builtins.attrNames homelab))}"
        "TECHNITIUM_URL=http://127.0.0.1:${toString homelab.${hostName}.services.technitium.port}"
        "TECHNITIUM_TOKEN_FILE=${config.services.secretspec.secrets.TECHNITIUM_API_KEY.path}"
      ];
      ExecStart = lib.getExe (pkgs.callPackage ../../pkgs/kea-technitium-ddns { });
    };
  };
  systemd.timers.kea-technitium-ddns = {
    description = "Periodic Kea to Technitium DNS sync";
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "1min";
      OnUnitActiveSec = "1min";
      Persistent = true;
    };
  };
  # Sync NixOS ACME wildcard certs into cluster TLS secrets for edge Traefik.
  systemd.services.traefik-cert-sync = {
    description = "Sync ACME wildcard certs into cluster TLS secrets";
    after = [
      "network.target"
      "k3s.service"
    ];
    serviceConfig = {
      Type = "oneshot";
      User = "root";
      Group = "root";
      Environment = [
        "KUBECONFIG=/etc/rancher/k3s/k3s.yaml"
        # Literal quotes: systemd splits unquoted Environment values on spaces
        # and silently drops the extra words ("Invalid environment assignment").
        ''"NAMESPACES=edge default"''
      ];
      ExecStart = lib.getExe (pkgs.callPackage ../../pkgs/traefik-cert-sync { });
    };
  };
  systemd.timers.traefik-cert-sync = {
    description = "Periodic ACME to cluster TLS secret sync";
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "5min";
      OnUnitActiveSec = "1h";
      Persistent = true;
    };
  };
  # Configure Technitium DNS Server built-in zones, blocklists, and forwarders
  systemd.services.configure-technitium = {
    description = "Configure Technitium DNS Server via API";
    after = [
      "network.target"
      "technitium-dns-server.service"
    ];
    requires = [ "technitium-dns-server.service" ];
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "oneshot";
      User = "root";
      Group = "root";
      Environment = [
        "TECHNITIUM_URL=http://0.0.0.0:${toString homelab.${hostName}.services.technitium.port}"
        "TECHNITIUM_TOKEN_FILE=${config.services.secretspec.secrets.TECHNITIUM_API_KEY.path}"
        "TECHNITIUM_ZONE_RECORDS_FILE=${zoneRecordsFile}"
        "TECHNITIUM_FORWARDER_ZONES_FILE=${forwarderZonesFile}"
        "TECHNITIUM_BLOCKLISTS_FILE=${blocklistUrlsFile}"
        "TECHNITIUM_FORWARDERS_FILE=${forwardersFile}"
      ];
      # configure-technitium.ts is run directly by bun from the store
      # (rather than inlined via builtins.readFile) so its `${...}`
      # template literals don't need Nix `''${...}` escaping.
      ExecStart = "${lib.getExe pkgs.bun} ${./configure-technitium.ts}";
    };
  };
}
