{
  config,
  ekaPkgs,
  homelab,
  inputs,
  lib,
  stablePkgs,
  system,
  unstablePkgs,
  ...
}:
let
  ipv4NetworkPrefix = "192.168";
  ipv6NetworkPrefix = "fdbd:2025:0518";
  homeVlanId = "10";
  guestVlanId = "20";
  iotVlanId = "30";
in
{
  imports = [
    ../../modules/os/nix.nix
    ../../modules/os/security.nix
    ../../modules/os/home-manager.nix
    ../../modules/os/users/toyvo.nix
    ../../modules/nixos/ids.nix
    ../../modules/nixos/k3s.nix
    ../../modules/nixos/netbird.nix
    ../../modules/nixos/boot.nix
    ../../modules/nixos/networking.nix
    ../../modules/nixos/system.nix
    ../../modules/nixos/monitoring
    inputs.catppuccin.nixosModules.catppuccin
    inputs.disko.nixosModules.disko
    inputs.home-manager.nixosModules.default
    inputs.nix-index-database.nixosModules.nix-index
    inputs.nixos-unstable.nixosModules.notDetected
    inputs.nur.modules.nixos.default
    inputs.secretspec.nixosModules.default
    inputs.preservation.nixosModules.preservation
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
  catppuccin = {
    enable = true;
    autoEnable = true;
  };
  hardware.cpu.intel.updateMicrocode = true;
  networking = {
    hostName = "Protectli";
    networkmanager.enable = lib.mkForce false;
    domain = "diekvoss.net";
    useNetworkd = true;
    useDHCP = false;
    nameservers = [
      "9.9.9.9"
      "149.112.112.112"
    ];
    # knot.toyvo.dev: do NOT pin in extraHosts. A hosts pin is
    # protocol-blind — it also hijacks the HTTPS fetch path
    # (tangled.org 307-redirects git-upload-pack to knot.toyvo.dev:443,
    # where the nas's NetBird IP has no listener; Traefik terminates
    # 443 on the router/LAN path). The NetBird-IP pin now lives only in
    # SSH (programs.ssh HostName in ./home.nix), where it belongs:
    # Cloudflare-proxied DNS can't carry git-over-SSH pushes.
    nat = {
      enable = true;
      externalInterface = "enp1s0";
      internalInterfaces = [
        "br0"
        "br0.${homeVlanId}"
        "br0.${guestVlanId}"
        "br0.${iotVlanId}"
      ];
    };
    firewall = {
      enable = true;
      # Port 53 is for DNS, 22 is for SSH, 67/68 is for DHCP, 80 is for HTTP, 443 is for HTTPS
      interfaces.enp1s0 = {
        allowedTCPPorts = [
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
          80
          443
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
    plymouth.enable = false; # headless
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
      "ahci"
      "xhci_pci"
      "usb_storage"
      "usbhid"
      "sd_mod"
    ];
    kernelModules = [ "kvm-intel" ];
  };
  nixcfg = {
    # NetBird cloud (replaces manual WireGuard).
    netbird.enable = true;
    nix.enable = true;
    k3s = {
      enable = true;
      role = "agent";
      serverAddr = "https://10.1.0.3:6443";
      tokenFile = config.services.secretspec.secrets.K3S_TOKEN.path;
      # Node IP 10.1.0.6 lives on enp1s0 (DHCP from the router).
      firewallInterfaces = [ "enp1s0" ];
    };
    security.enable = true;
    home-manager.enable = true;
    networking.enable = true;
    system.enable = true;
    boot.enable = true;
  };
  # NOTE: the Proton Pass PAT is NOT in sops. Like the age key at
  # at /var/lib/secretspec/proton-pass-pat (0600 root), provisioned by hand
  # on the host. See the ExecStartPre hook below.
  # Protectli pilot: provision k3s-token from Proton Pass at runtime.
  # sops secret retained as instant rollback (repoint tokenFile above).
  services.secretspec = {
    enable = true;
    # Dedicated per-host manifest (only K3S_TOKEN): the root manifest would
    # put all ~90 declarations into the plan as required secrets. writeText
    # keeps the manifest in the toplevel closure — a plain path literal
    # stringifies to a flake-source store path that is not a dependency of
    # the plan derivation and disappears after GC (refresh then fails with
    # a misleading "No secretspec.toml found").
    manifest = unstablePkgs.writeText "protectli-secretspec.toml" (builtins.readFile ./secretspec.toml);
    profile = "default";
    buildFeatures = [ "cli" ];
    extraPackages = [ unstablePkgs.proton-pass-cli ];
    useSystemdActivation = true;
  };
  # pass-cli (protonpass provider) keeps its session as root: filesystem key
  # storage so it survives reboots (kernel keyring does not), in a persisted
  # dir the sandboxed service may write (ProtectHome hides /root).
  systemd.services.secretspec = {
    serviceConfig = {
      Environment = [
        "PROTON_PASS_KEY_PROVIDER=fs"
        "PROTON_PASS_SESSION_DIR=/var/lib/secretspec/pass-session"
        "HOME=/var/lib/secretspec/home"
      ];
      ReadWritePaths = [
        "/var/lib/secretspec/pass-session"
        "/var/lib/secretspec/home"
      ];
      # Lazy PAT session renewal: PAT sessions expire after 2h, so check
      # validity on every refresh and only re-login when actually expired.
      # Warn-and-continue: a failed login must not block refresh from
      # falling back to the encrypted cache.
      ExecStartPre = toString (
        unstablePkgs.writeShellScript "secretspec-protonpass-login" ''
          if pass-cli info >/dev/null 2>&1; then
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
          pass-cli logout --force >/dev/null 2>&1 || true
          pass-cli login || echo "secretspec: WARNING pass-cli login failed; refresh will fall back to encrypted cache" >&2
          exit 0
        ''
      );
    };
  };
  # Pin netbird-wt0 uid/gid: dynamic allocation shifted when nixpkgs added
  # systemd-oom, stranding the persisted config.json under the old uid
  # (now systemd-oom's). 363 is free in ids.uids/gids on this host.
  users.users.netbird-wt0 = {
    uid = 363;
    group = "netbird-wt0";
  };
  users.groups.netbird-wt0.gid = 363;
  # Same pin for kea: /var/lib/kea is persisted, and the sequential-by-name
  # dynamic allocation reshuffles on every generation change (pinning
  # netbird-wt0 shifted every later name). 364 is free in ids on this host.
  users.users.kea = {
    uid = 364;
    group = "kea";
  };
  users.groups.kea.gid = 364;
  # Order k3s after the secretspec refresh and restart it on token change:
  # on tmpfs root /run/secretspec is empty until the first refresh publishes.
  services.secretspec.secrets.K3S_TOKEN.units = [ "k3s.service" ];
  # DynamicUser tries to migrate the pre-existing (bind-mounted)
  # /var/lib/kea to /var/lib/private and fails with EBUSY (status 238).
  # Run as the kea system user against the persisted dir instead.
  systemd.services.kea-dhcp4-server.serviceConfig.DynamicUser = lib.mkForce false;
  systemd.services.kea-dhcp6-server.serviceConfig.DynamicUser = lib.mkForce false;
  # With DynamicUser off nothing creates /run/kea owned by kea anymore
  # (pid + logger lockfiles, control socket); declare it explicitly.
  systemd.services.kea-dhcp4-server.serviceConfig.RuntimeDirectory = "kea";
  systemd.services.kea-dhcp6-server.serviceConfig.RuntimeDirectory = "kea";
  # The exporter shares kea's /run/kea runtime dir; a second DynamicUser
  # identity fights over it (233/RUNTIME_DIRECTORY). Run it as the kea
  # user too (stateless, only connects to kea's control socket).
  systemd.services.prometheus-kea-exporter.serviceConfig.DynamicUser = lib.mkForce false;
  systemd.services.prometheus-kea-exporter.serviceConfig.User = lib.mkForce "kea";
  systemd.services.prometheus-kea-exporter.serviceConfig.Group = lib.mkForce "kea";
  # Activation scripts don't run at boot, so on tmpfs root nothing would
  # reinstall /run/secrets after a reboot (k3s then waits on the token
  # forever). The systemd unit installs them at every boot instead.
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
        matchConfig.Name = "enp1s0";
        networkConfig.DHCP = "ipv4";
        dhcpV4Config = {
          UseDNS = false;
        };
        linkConfig.RequiredForOnline = "routable";
      };
      networks.lan0 = {
        matchConfig.Name = "enp2s0 enp3s0 enp4s0";
        # Bridge ports only; never gate boot on their carrier (often unplugged).
        linkConfig.RequiredForOnline = "no";
        networkConfig.Bridge = "br0";
      };
      networks.br0 = {
        matchConfig.Name = "br0";
        # No slaves with carrier when LAN ports are empty; don't gate boot.
        linkConfig.RequiredForOnline = "no";
        address = [
          "${ipv4NetworkPrefix}.0.1/24"
          "${ipv6NetworkPrefix}::1/64"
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
        linkConfig.RequiredForOnline = "no";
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
        linkConfig.RequiredForOnline = "no";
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
        linkConfig.RequiredForOnline = "no";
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
  services.monitoring.enable = true;
  services = {
    openssh = {
      enable = true;
      settings.PasswordAuthentication = false;
    };
    kea =
      let
        reserved = 64;
      in
      {
        dhcp4 = {
          enable = true;
          settings = {
            interfaces-config = {
              interfaces = [
                "br0"
                "br0.${homeVlanId}"
                "br0.${guestVlanId}"
                "br0.${iotVlanId}"
              ];
              dhcp-socket-type = "raw";
            };
            lease-database = {
              name = "/var/lib/kea/dhcp4.leases";
              persist = true;
              type = "memfile";
            };
            control-socket = {
              socket-type = "unix";
              socket-name = "/run/kea/kea-dhcp4.socket";
            };
            authoritative = true;
            renew-timer = 3600 * 5;
            rebind-timer = 3600 * 8;
            valid-lifetime = 3600 * 9;
            subnet4 = [
              {
                id = 1;
                pools = [
                  {
                    pool = "${ipv4NetworkPrefix}.0.${toString reserved} - ${ipv4NetworkPrefix}.0.254";
                  }
                ];
                subnet = "${ipv4NetworkPrefix}.0.0/24";
                option-data = [
                  {
                    name = "routers";
                    data = "${ipv4NetworkPrefix}.0.1";
                  }
                ];
              }
              {
                id = lib.strings.toInt homeVlanId;
                pools = [
                  {
                    pool = "${ipv4NetworkPrefix}.${homeVlanId}.${toString reserved} - ${ipv4NetworkPrefix}.${homeVlanId}.254";
                  }
                ];
                subnet = "${ipv4NetworkPrefix}.${homeVlanId}.0/24";
                option-data = [
                  {
                    name = "routers";
                    data = "${ipv4NetworkPrefix}.${homeVlanId}.1";
                  }
                ];
              }
              {
                id = lib.strings.toInt guestVlanId;
                pools = [
                  {
                    pool = "${ipv4NetworkPrefix}.${guestVlanId}.${toString reserved} - ${ipv4NetworkPrefix}.${guestVlanId}.254";
                  }
                ];
                subnet = "${ipv4NetworkPrefix}.${guestVlanId}.0/24";
                option-data = [
                  {
                    name = "routers";
                    data = "${ipv4NetworkPrefix}.${guestVlanId}.1";
                  }
                ];
              }
              {
                id = lib.strings.toInt iotVlanId;
                pools = [
                  {
                    pool = "${ipv4NetworkPrefix}.${iotVlanId}.${toString reserved} - ${ipv4NetworkPrefix}.${iotVlanId}.254";
                  }
                ];
                subnet = "${ipv4NetworkPrefix}.${iotVlanId}.0/24";
                option-data = [
                  {
                    name = "routers";
                    data = "${ipv4NetworkPrefix}.${iotVlanId}.1";
                  }
                ];
              }
            ];
            option-data = [
              {
                name = "domain-name-servers";
                data = "9.9.9.9, 149.112.112.112";
              }
              {
                name = "domain-search";
                data = "diekvoss.internal, diekvoss.net, diekvoss.com";
              }
            ];
            loggers = [
              {
                name = "kea-dhcp4";
                output_options = [
                  {
                    output = "/var/log/kea/kea-dhcp4.log";
                    maxver = 10;
                  }
                ];
                severity = "INFO";
              }
            ];
          };
        };
        dhcp6 = {
          enable = true;
          settings = {
            interfaces-config.interfaces = [
              "br0"
              "br0.${homeVlanId}"
              "br0.${guestVlanId}"
              "br0.${iotVlanId}"
            ];
            lease-database = {
              name = "/var/lib/kea/dhcp6.leases";
              persist = true;
              type = "memfile";
            };
            renew-timer = 3600 * 5;
            rebind-timer = 3600 * 8;
            valid-lifetime = 3600 * 9;
            preferred-lifetime = 3600 * 7;
            subnet6 = [
              {
                id = 1;
                pools = [
                  {
                    pool = "${ipv6NetworkPrefix}::${lib.toHexString reserved} - ${ipv6NetworkPrefix}::ffff";
                  }
                ];
                subnet = "${ipv6NetworkPrefix}::/64";
              }
              {
                id = lib.strings.toInt homeVlanId;
                pools = [
                  {
                    pool = "${ipv6NetworkPrefix}:${homeVlanId}::${lib.toHexString reserved} - ${ipv6NetworkPrefix}:${homeVlanId}::ffff";
                  }
                ];
                subnet = "${ipv6NetworkPrefix}:${homeVlanId}::/64";
              }
              {
                id = lib.strings.toInt guestVlanId;
                pools = [
                  {
                    pool = "${ipv6NetworkPrefix}:${guestVlanId}::${lib.toHexString reserved} - ${ipv6NetworkPrefix}:${guestVlanId}::ffff";
                  }
                ];
                subnet = "${ipv6NetworkPrefix}:${guestVlanId}::/64";
              }
              {
                id = lib.strings.toInt iotVlanId;
                pools = [
                  {
                    pool = "${ipv6NetworkPrefix}:${iotVlanId}::${lib.toHexString reserved} - ${ipv6NetworkPrefix}:${iotVlanId}::ffff";
                  }
                ];
                subnet = "${ipv6NetworkPrefix}:${iotVlanId}::/64";
              }
            ];
            option-data = [
              {
                name = "dns-servers";
                data = "2620:fe::fe, 2620:fe::9";
              }
              {
                name = "domain-search";
                data = "diekvoss.internal, diekvoss.net, diekvoss.com";
              }
            ];
            loggers = [
              {
                name = "kea-dhcp6";
                output_options = [
                  {
                    output = "/var/log/kea/kea-dhcp6.log";
                    maxver = 10;
                  }
                ];
                severity = "INFO";
              }
            ];
          };
        };
      };
  };
  disko.devices = {
    disk.sda = {
      type = "disk";
      device = "/dev/sda";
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
                "@nix" = {
                  mountOptions = [
                    "compress=zstd"
                    "noatime"
                  ];
                  mountpoint = "/nix";
                };
                "@persistent" = {
                  mountOptions = [
                    "compress=zstd"
                    "noatime"
                  ];
                  mountpoint = "/persistent";
                };
              };
            };
          };
        };
      };
    };
    nodev."/" = {
      fsType = "tmpfs";
      mountOptions = [
        "size=2G"
        "mode=755"
      ];
    };
  };
  # Static machine-id: tmpfs root + flaky inInitrd preservation minted a
  # fresh id almost every boot, and herdr-core derives its identity from it
  # (new machine-id -> regenerated core id -> "different core" mismatch).
  # A fixed per-host id is exactly what machine-id is for; value adopted
  # from the live system so the current herdr core stays valid.
  environment.etc."machine-id".text = "7647ab6a7ede4c0db3d6fb1d3d3fbf9f";
  preservation.enable = true;
  preservation.preserveAt."/persistent" = {
    directories = [
      # System state
      "/var/lib/nixos"
      "/var/lib/systemd"
      "/var/log"

      # DHCP leases (kea)
      "/var/lib/kea"

      # k3s agent state (node password, kubelet certs, containerd cache) —
      # without this the node gets a new identity every boot and cannot rejoin.
      "/var/lib/rancher"

      # secretspec sealed provider credentials + encrypted offline cache —
      # without this `secretspec nixos link` must be re-run after every boot.
      "/var/lib/secretspec"

      # NetBird peer identity (WireGuard key + config.json) — without it
      # every boot enrolls a new peer with the setup key.
      {
        directory = "/var/lib/netbird-wt0";
        user = "netbird-wt0";
        group = "netbird-wt0";
        mode = "0700";
      }
    ];

    files = [
      # k3s agent node identity: the agent mints it in tmpfs /etc on every
      # boot and the server rejects mismatches, so the node can never
      # rejoin. Persist the file; the password stabilizes after one last
      # server-side clear + re-registration.
      {
        file = "/etc/rancher/node/password";
        mode = "0600";
      }
      # SSH host keys as files (not the whole /etc/ssh dir,
      # which would hide NixOS-generated sshd_config)
      {
        file = "/etc/ssh/ssh_host_ed25519_key";
        mode = "0600";
      }
      {
        file = "/etc/ssh/ssh_host_ed25519_key.pub";
        mode = "0644";
      }
      {
        file = "/etc/ssh/ssh_host_mldsa44_ed25519_key";
        mode = "0600";
      }
      {
        file = "/etc/ssh/ssh_host_mldsa44_ed25519_key.pub";
        mode = "0644";
      }
      {
        file = "/etc/ssh/ssh_host_rsa_key";
        mode = "0600";
      }
      {
        file = "/etc/ssh/ssh_host_rsa_key.pub";
        mode = "0644";
      }
    ];

    users.toyvo = {
      directories = [
        ".ssh"
        "nixcfg"
        # herdr + herdr-core mutable settings, auth, and session state
        # (XDG config + data + state; caches rebuild and are intentionally skipped).
        ".config/herdr"
        ".config/herdr-core"
        ".local/share/herdr"
        ".local/share/herdr-core"
        ".local/state/herdr"
        ".local/state/herdr-core"
        # Imperative per-user Proton Pass PAT for HM secretspec lazy re-login
        ".local/state/protonpass"
        # HM secretspec state + pass-cli fs session + normalized key farm:
        # without these, a tmpfs reboot wipes them and they only come back
        # if the boot-time HM activation refresh succeeds (it races
        # network/DNS; 2026-12-24 failure broke git/jj signing).
        ".local/state/secretspec"
        ".local/state/secretspec-keys"
        ".local/share/proton-pass-cli"
      ];
    };
  };

  # Ensure preserved directories are created with correct permissions
  systemd.tmpfiles.rules = [
    "d /persistent/etc/ssh 0755 root root -"
    "d /persistent/var/lib/kea 0755 kea kea -"
    "d /persistent/var/log 0755 root root -"
    "d /persistent/home/toyvo/nixcfg 0755 toyvo toyvo -"
    "d /persistent/home/toyvo/.local/state/protonpass 0700 toyvo toyvo -"
    "d /persistent/home/toyvo/.local/state/secretspec 0700 toyvo toyvo -"
    "d /persistent/home/toyvo/.local/state/secretspec-keys 0700 toyvo toyvo -"
    "d /persistent/home/toyvo/.local/share/proton-pass-cli 0700 toyvo toyvo -"
    "d /var/lib/secretspec/pass-session 0700 root root -"
    "d /var/lib/secretspec/home 0700 root root -"
  ];
}
