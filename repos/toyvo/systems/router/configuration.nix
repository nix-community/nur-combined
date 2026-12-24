{
  config,
  ekaPkgs,
  homelab,
  inputs,
  lib,
  pkgs,
  stablePkgs,
  system,
  unstablePkgs,
  ...
}:
let
  ipv4NetworkPrefix = "10.1";
  ipv6NetworkPrefix = "fdcd:2022:1118";
  homeVlanId = "10";
  guestVlanId = "20";
  iotVlanId = "30";
  inherit (config.networking) hostName;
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
        name = "git";
        ttl = "300";
        type = "A";
        value = "10.1.0.1";
        zone = "toyvo.dev";
      }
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
        name = "git";
        ttl = "300";
        type = "AAAA";
        value = "${ipv6NetworkPrefix}::1";
        zone = "toyvo.dev";
      }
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
        name = "git";
        ttl = "300";
        type = "HTTPS";
        zone = "toyvo.dev";
        svcPriority = "1";
        svcTargetName = ".";
        svcParams = "alpn|h2";
      }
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
      # Tangled knot/spindle: same A/AAAA/HTTPS triplet pattern as git/cache
      # above (LAN edge at the router, no ECH param; public DNS via dyndns).
      {
        name = "knot";
        ttl = "300";
        type = "A";
        value = "10.1.0.1";
        zone = "toyvo.dev";
      }
      {
        name = "spindle";
        ttl = "300";
        type = "A";
        value = "10.1.0.1";
        zone = "toyvo.dev";
      }
      {
        name = "knot";
        ttl = "300";
        type = "AAAA";
        value = "${ipv6NetworkPrefix}::1";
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
        name = "knot";
        ttl = "300";
        type = "HTTPS";
        zone = "toyvo.dev";
        svcPriority = "1";
        svcTargetName = ".";
        svcParams = "alpn|h2";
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
  imports = [
    ../../modules/os/nix.nix
    ../../modules/os/security.nix
    ../../modules/os/home-manager.nix
    ../../modules/os/users/toyvo.nix
    ../../modules/nixos/ids.nix
    ../../modules/nixos/boot.nix
    ../../modules/nixos/networking.nix
    ../../modules/nixos/system.nix
    ../../modules/nixos/k3s.nix
    ../../modules/nixos/netbird.nix
    # NOTE: do NOT also import ../../modules/nixos/monitoring here.
    # internet.nix already pulls in ./default.nix via its own imports, and
    # importing the directory a second time loads default.nix twice under
    # different keys, which fails with "option `services.monitoring.enable'
    # is already declared".
    ../../modules/nixos/monitoring/internet.nix
    ./kea.nix
    inputs.catppuccin.nixosModules.catppuccin
    inputs.disko.nixosModules.disko
    inputs.home-manager.nixosModules.default
    inputs.nix-index-database.nixosModules.nix-index
    inputs.nixos-unstable.nixosModules.notDetected
    inputs.nur.modules.nixos.default
    inputs.secretspec.nixosModules.default
  ];
  catppuccin = {
    enable = true;
    autoEnable = true;
  };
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
  hardware.cpu.intel.updateMicrocode = true;
  powerManagement.cpuFreqGovernor = lib.mkDefault "powersave";
  networking = {
    hostName = "router";
    networkmanager.enable = lib.mkForce false;
    domain = "diekvoss.net";
    useNetworkd = true;
    useDHCP = false;
    nameservers = [ "127.0.0.1" ];
    # Local /etc/hosts backup for when DNS is down or during bootstrap
    hosts = {
      "127.0.0.1" = [ "localhost" ];
      "::1" = [ "localhost" ];
    }
    // (lib.pipe homelab [
      (lib.filterAttrs (
        _: host:
        lib.hasPrefix "${ipv4NetworkPrefix}.0." (host.ip or "")
        || lib.hasPrefix "${ipv4NetworkPrefix}.${homeVlanId}." (host.ip or "")
        || lib.hasPrefix "10.200." (host.ip or "")
      ))
      (lib.mapAttrsToList (
        name: host:
        lib.nameValuePair host.ip [
          "${name}.diekvoss.net"
          name
        ]
      ))
      lib.listToAttrs
    ]);
    nat = {
      enable = true;
      externalInterface = "enp2s0";
      internalInterfaces = [
        "br0"
        "br0.${homeVlanId}"
        "br0.${guestVlanId}"
        "br0.${iotVlanId}"
      ];
    };
    firewall = {
      enable = true;
      # Port 53 is for DNS, 22 is git-over-SSH (relayed to the nas), 2222 is the
      # router's own SSH, 67/68 is for DHCP, 80 is for HTTP, 443 is for HTTPS
      interfaces.enp2s0 = {
        allowedTCPPorts = [
          # this is NOT ssh into the router, but the relay to git
          22
          # tangled knot git-over-SSH relay (2223 -> nas:2222)
          2223
          80
          443
        ];
        allowedUDPPorts = [
          443
        ];
      };
      interfaces.br0 = {
        allowedTCPPorts = [
          53
          22
          2223
          2222
          80
          443
          homelab.${hostName}.services.technitium.port
        ];
        allowedUDPPorts = [
          53
          67
          68
          443
        ];
      };
      interfaces."br0.${homeVlanId}" = {
        allowedTCPPorts = [ 53 ];
        allowedUDPPorts = [
          53
          67
          68
        ];
      };
      interfaces."br0.${guestVlanId}" = {
        allowedTCPPorts = [ 53 ];
        allowedUDPPorts = [
          53
          67
          68
        ];
      };
      interfaces."br0.${iotVlanId}" = {
        allowedTCPPorts = [ 53 ];
        allowedUDPPorts = [
          53
          67
          68
        ];
      };
    };
    nftables.tables.vlan-isolation = {
      family = "inet";
      content = ''
        chain forward {
          type filter hook forward priority filter; policy accept;

          # Allow established/related traffic (enables CDWifi->IoT return traffic)
          ct state established,related accept

          # Allow CDWifi (br0) to initiate connections to IoT (VLAN 30)
          iifname "br0" oifname "br0.${homeVlanId}" accept
          iifname "br0" oifname "br0.${iotVlanId}" accept

          # Guest (VLAN 20): drop all forwarding to private subnets
          iifname "br0.${guestVlanId}" ip daddr { 10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16 } drop
          iifname "br0.${guestVlanId}" ip6 daddr { fc00::/7 } drop

          # IoT (VLAN 30): drop all forwarding to private subnets
          iifname "br0.${iotVlanId}" ip daddr { 10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16 } drop
          iifname "br0.${iotVlanId}" ip6 daddr { fc00::/7 } drop
        }
      '';
    };
  };
  boot = {
    kernel.sysctl = {
      # Prevent IP spoofing
      "net.ipv4.conf.all.rp_filter" = 1;
      "net.ipv4.conf.default.rp_filter" = 1;
      # Ignore ICMP redirects
      "net.ipv4.conf.all.accept_redirects" = 0;
      "net.ipv6.conf.all.accept_redirects" = 0;
      # Don't send ICMP redirects
      "net.ipv4.conf.all.send_redirects" = 0;
      # Log martian packets
      "net.ipv4.conf.all.log_martians" = 1;
      # Ignore broadcast pings
      "net.ipv4.icmp_echo_ignore_broadcasts" = 1;
      # SYN flood protection
      "net.ipv4.tcp_syncookies" = 1;
    };
    loader.systemd-boot.enable = true;
    loader.efi.canTouchEfiVariables = true;
    initrd.availableKernelModules = [
      "xhci_pci"
      "ahci"
      "nvme"
      "usb_storage"
      "usbhid"
      "sd_mod"
      "sdhci_pci"
    ];
    kernelModules = [ "kvm-intel" ];
  };
  virtualisation.containers.enable = true;
  nixcfg = {
    # NetBird cloud (replaces manual WireGuard). Routing peer for the
    # home LAN (10.1.0.0/24, 10.200.0.0/16) — the Network itself is
    # configured in the NetBird dashboard.
    netbird = {
      enable = true;
      routingPeer = true;
    };
    nix.enable = true;
    k3s = {
      enable = true;
      role = "server";
      clusterInit = false;
      serverAddr = "https://10.1.0.3:6443";
      tokenFile = config.services.secretspec.secrets.K3S_TOKEN.path;
      # kube-router iptables netpol panics (`cmp sreg undef`) verifying
      # FORWARD rules against the nft-owned chain (see nas for the full
      # story). No NetworkPolicy resources exist cluster-wide.
      extraFlags = [ "--disable-network-policy" ];
      # Edge workloads allowed: kubelet on, but the node taint keeps
      # everything except the Traefik DaemonSet off this box.
      disableAgent = false;
      nodeTaints = [ "dedicated=edge:NoSchedule" ];
      # Pin k3s to the LAN IP: the WAN IP churns (ISP DHCP) and a changed
      # advertise address wedges etcd cluster membership on restart.
      nodeIP = "10.1.0.1";
      # Traefik must be enabled on EVERY server: k3s shares one Addon
      # object per packaged chart, and a server with --disable=traefik
      # deletes it cluster-wide (observed: router join uninstalled Traefik
      # 26s later). No pods land here (no kubelet).
      traefik.enable = true;
      # enp2s0 is WAN-facing (toyvo.dev is public); k3s ports stay on LAN.
      firewallInterfaces = [ "br0" ];
      extraSANs = [
        "10.1.0.1"
        "router"
        "router.diekvoss.net"
      ];
    };
    security.enable = true;
    home-manager.enable = true;
    networking.enable = true;
    system.enable = true;
    boot.enable = true;
  };
  nixcfg.users.toyvo.enable = true;
  security.sudo.extraConfig = ''
    %wheel ALL=(ALL) NOPASSWD: /run/current-system/sw/bin/nixos-container *
    %wheel ALL=(ALL) NOPASSWD: /run/current-system/sw/bin/journalctl *
    %wheel ALL=(ALL) NOPASSWD: /run/current-system/sw/bin/systemctl status *
    # TEMPORARY DEBUG: passwordless k3s for faster agent-driven diagnostics.
    %wheel ALL=(ALL) NOPASSWD: /run/current-system/sw/bin/k3s *
    %wheel ALL=(ALL) NOPASSWD: /run/current-system/sw/bin/kubectl *
  '';
  systemd = {
    network = {
      enable = true;
      networks.wan0 = {
        matchConfig.Name = "enp2s0";
        networkConfig.DHCP = "ipv4";
        dhcpV4Config = {
          UseDNS = false;
        };
        linkConfig.RequiredForOnline = "routable";
      };
      networks.lan0 = {
        matchConfig.Name = "enp3s0 enp4s0 enp5s0";
        networkConfig.Bridge = "br0";
      };
      networks.br0 = {
        matchConfig.Name = "br0";
        address = [
          "${ipv4NetworkPrefix}.0.1/24"
          "${ipv6NetworkPrefix}::1/64"
        ];
        routes = [
          {
            Destination = "10.200.0.0/16";
            Gateway = "${ipv4NetworkPrefix}.0.3";
          }
        ];
        networkConfig = {
          IPMasquerade = "ipv4";
          MulticastDNS = true;
          IPv6SendRA = true;
        };
        ipv6SendRAConfig = {
          EmitDNS = true;
          DNS = [ "${ipv6NetworkPrefix}::1" ];
        };
        ipv6Prefixes = [
          { Prefix = "${ipv6NetworkPrefix}::/64"; }
        ];
        vlan = [
          "br0.${homeVlanId}"
          "br0.${guestVlanId}"
          "br0.${iotVlanId}"
        ];
      };
      networks."br0.${homeVlanId}" = {
        matchConfig.Name = "br0.${homeVlanId}";
        address = [
          "${ipv4NetworkPrefix}.${homeVlanId}.1/24"
          "${ipv6NetworkPrefix}:${homeVlanId}::1/64"
        ];
        networkConfig = {
          IPMasquerade = "ipv4";
          IPv6SendRA = true;
        };
        ipv6SendRAConfig = {
          EmitDNS = true;
          DNS = [ "${ipv6NetworkPrefix}:${homeVlanId}::1" ];
        };
        ipv6Prefixes = [
          { Prefix = "${ipv6NetworkPrefix}:${homeVlanId}::/64"; }
        ];
      };
      networks."br0.${guestVlanId}" = {
        matchConfig.Name = "br0.${guestVlanId}";
        address = [
          "${ipv4NetworkPrefix}.${guestVlanId}.1/24"
          "${ipv6NetworkPrefix}:${guestVlanId}::1/64"
        ];
        networkConfig = {
          IPMasquerade = "ipv4";
          IPv6SendRA = true;
        };
        ipv6SendRAConfig = {
          EmitDNS = true;
          DNS = [ "${ipv6NetworkPrefix}:${guestVlanId}::1" ];
        };
        ipv6Prefixes = [
          { Prefix = "${ipv6NetworkPrefix}:${guestVlanId}::/64"; }
        ];
      };
      networks."br0.${iotVlanId}" = {
        matchConfig.Name = "br0.${iotVlanId}";
        address = [
          "${ipv4NetworkPrefix}.${iotVlanId}.1/24"
          "${ipv6NetworkPrefix}:${iotVlanId}::1/64"
        ];
        networkConfig = {
          IPMasquerade = "ipv4";
          IPv6SendRA = true;
        };
        ipv6SendRAConfig = {
          EmitDNS = true;
          DNS = [ "${ipv6NetworkPrefix}:${iotVlanId}::1" ];
        };
        ipv6Prefixes = [
          { Prefix = "${ipv6NetworkPrefix}:${iotVlanId}::/64"; }
        ];
      };
      netdevs.br0.netdevConfig = {
        Name = "br0";
        Kind = "bridge";
        MACAddress = "none";
      };
      netdevs."br0.${homeVlanId}" = {
        netdevConfig = {
          Name = "br0.${homeVlanId}";
          Kind = "vlan";
        };
        vlanConfig.Id = lib.strings.toInt homeVlanId;
      };
      netdevs."br0.${guestVlanId}" = {
        netdevConfig = {
          Name = "br0.${guestVlanId}";
          Kind = "vlan";
        };
        vlanConfig.Id = lib.strings.toInt guestVlanId;
      };
      netdevs."br0.${iotVlanId}" = {
        netdevConfig = {
          Name = "br0.${iotVlanId}";
          Kind = "vlan";
        };
        vlanConfig.Id = lib.strings.toInt iotVlanId;
      };
      links.br0 = {
        matchConfig.OriginalName = "br0";
        linkConfig.MACAddressPolicy = "none";
      };
    };
  };
  services = {
    fail2ban = {
      enable = true;
      maxretry = 5;
      bantime = "1h";
    };
    openssh = {
      enable = true;
      openFirewall = false;
      # 22 is reserved for git-over-SSH (relayed to the nas); admin SSH moves here
      ports = [ 2222 ];
      settings.PasswordAuthentication = false;
    };
    resolved = {
      enable = true;
    };
    technitium-dns-server = {
      enable = true;
      openFirewall = false;
    };
    # Alloy scrapes local exporters and pushes to Prometheus remote-write
    monitoring = {
      enable = true;
      internet.enable = true;
      alloyExtraConfig = ''
        prometheus.scrape "technitium" {
          targets = [{"__address__" = "localhost:9187"}]
          forward_to = [prometheus.relabel.instance.receiver]
          scrape_interval = "30s"
        }
        // Traefik edge metrics (DaemonSet hostNetwork, metrics on loopback)
        prometheus.scrape "traefik" {
          targets = [{"__address__" = "127.0.0.1:8082"}]
          forward_to = [prometheus.relabel.instance.receiver]
          scrape_interval = "30s"
        }
      '';
      textfileDirectory = "/var/lib/alloy/textfiles";
    };
    cloudflare-dyndns = {
      enable = true;
      domains = [
        "toyvo.dev"
        "cache.toyvo.dev"
        "git.toyvo.dev"
        "knot.toyvo.dev"
        "spindle.toyvo.dev"
      ];
      proxied = true;
      apiTokenFile = config.services.secretspec.secrets.CLOUDFLARE_W_DNS_R_ZONE_TOKEN.path;
    };
  };
  # git.toyvo.dev resolves to the router; relay TCP/22 to the nas so
  # `git clone forgejo@git.toyvo.dev:user/repo.git` works on the standard
  # port. Note: the nas sees the router as the connecting client for all git
  # SSH sessions.
  systemd.services.git-ssh-relay = {
    description = "Relay SSH (port 22) to nas for forgejo git-over-SSH";
    after = [ "network.target" ];
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      ExecStart = "${pkgs.socat}/bin/socat TCP-LISTEN:22,bind=${homelab.router.ip},fork,reuseaddr TCP:${homelab.nas.ip}:22";
      Restart = "on-failure";
      RestartSec = "5s";
      DynamicUser = true;
      # port 22 is privileged
      AmbientCapabilities = "CAP_NET_BIND_SERVICE";
      CapabilityBoundingSet = "CAP_NET_BIND_SERVICE";
    };
  };
  # knot.toyvo.dev SSH: relay TCP/2223 on the router to the knot's SSH on the
  # nas (2222; nas sshd owns 22, router sshd owns 2222). Clone form:
  # ssh://git@knot.toyvo.dev:2223/<did>/<repo>. Mirrors git-ssh-relay above.
  systemd.services.knot-ssh-relay = {
    description = "Relay SSH (port 2223) to nas knot git-over-SSH";
    after = [ "network.target" ];
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      ExecStart = "${pkgs.socat}/bin/socat TCP-LISTEN:2223,bind=${homelab.router.ip},fork,reuseaddr TCP:${homelab.nas.ip}:2222";
      Restart = "on-failure";
      RestartSec = "5s";
      DynamicUser = true;
      AmbientCapabilities = "CAP_NET_BIND_SERVICE";
      CapabilityBoundingSet = "CAP_NET_BIND_SERVICE";
    };
  };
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
  security.acme =
    let
      cloudflare = {
        email = "collin@diekvoss.com";
        dnsProvider = "cloudflare";
        credentialFiles = {
          "CF_DNS_API_TOKEN_FILE" = config.services.secretspec.secrets.CLOUDFLARE_W_DNS_R_ZONE_TOKEN.path;
        };
      };
    in
    {
      acceptTerms = true;
      defaults.email = cloudflare.email;
      certs = {
        "diekvoss.net" = cloudflare // {
          extraDomainNames = [ "*.diekvoss.net" ];
        };
        "toyvo.dev" = cloudflare // {
          extraDomainNames = [ "*.toyvo.dev" ];
        };
      };
    };
  # Provision router secrets from Proton Pass at runtime (Protectli/nas
  # pattern). sops secrets retained as instant rollback during the pilot.
  # NOTE: the Proton Pass PAT is NOT in sops — imperative per-machine file
  # at /var/lib/secretspec/proton-pass-pat (0600 root), like the age key.
  services.secretspec = {
    enable = true;
    manifest = pkgs.writeText "router-secretspec.toml" (builtins.readFile ./secretspec.toml);
    profile = "default";
    buildFeatures = [ "cli" ];
    extraPackages = [ pkgs.proton-pass-cli ];
    useSystemdActivation = true;
  };
  # Order k3s after the secretspec refresh and restart it on token change.
  services.secretspec.secrets.K3S_TOKEN.units = [ "k3s.service" ];
  systemd.services.secretspec.serviceConfig = {
    Environment = [
      "PROTON_PASS_KEY_PROVIDER=fs"
      "PROTON_PASS_SESSION_DIR=/var/lib/secretspec/pass-session"
      "HOME=/var/lib/secretspec/home"
    ];
    ReadWritePaths = [
      "/var/lib/secretspec/pass-session"
      "/var/lib/secretspec/home"
    ];
    # Lazy PAT renewal (2h sessions): check validity, login only if expired.
    ExecStartPre = toString (
      pkgs.writeShellScript "secretspec-protonpass-login" ''
        pass_cli=${pkgs.proton-pass-cli}/bin/pass-cli
        if $pass_cli info >/dev/null 2>&1; then
          exit 0
        fi
        echo "secretspec: pass-cli session missing/expired, re-logging in with PAT" >&2
        pat_file=/var/lib/secretspec/proton-pass-pat
        if [ ! -f "$pat_file" ]; then
          echo "secretspec: WARNING $pat_file missing; refresh will fall back to encrypted cache" >&2
          exit 0
        fi
        IFS= read -r PROTON_PASS_PERSONAL_ACCESS_TOKEN < "$pat_file"
        export PROTON_PASS_PERSONAL_ACCESS_TOKEN
        $pass_cli logout --force >/dev/null 2>&1 || true
        $pass_cli login || echo "secretspec: WARNING pass-cli login failed; refresh will fall back to encrypted cache" >&2
        exit 0
      ''
    );
  };
  systemd.tmpfiles.rules = [
    "d /var/lib/secretspec/pass-session 0700 root root -"
    "d /var/lib/secretspec/home 0700 root root -"
  ];
  disko.devices.disk.nvme0n1 = {
    type = "disk";
    device = "/dev/nvme0n1";
    content = {
      type = "gpt";
      partitions = {
        ESP = {
          name = "ESP";
          size = "500M";
          type = "EF00";
          content = {
            type = "filesystem";
            format = "vfat";
            mountpoint = "/boot";
            extraArgs = [
              "-n"
              "BOOT"
            ];
          };
        };
        root = {
          size = "100%";
          content = {
            type = "btrfs";
            extraArgs = [
              "-f"
              "-L"
              "NIXOS"
            ];
            subvolumes = {
              "@" = {
                mountpoint = "/";
              };
              "@home" = {
                mountOptions = [ "compress=zstd" ];
                mountpoint = "/home";
              };
              "@var" = {
                mountOptions = [ "compress=zstd" ];
                mountpoint = "/var";
              };
              "@nix" = {
                mountOptions = [
                  "compress=zstd"
                  "noatime"
                ];
                mountpoint = "/nix";
              };
            };
          };
        };
      };
    };
  };
}
