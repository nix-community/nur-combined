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
    ../../modules/nixos/monitoring
    ../../modules/nixos/netbird.nix
    ../../modules/nixos/containers/minecraft.nix
    ../../modules/nixos/containers/vintagestory.nix
    ../../modules/nixos/containers/terraria.nix
    "${inputs.nixos-unstable}/nixos/modules/profiles/qemu-guest.nix"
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
  boot = {
    plymouth.enable = false; # headless
    loader.systemd-boot.enable = true;
    loader.efi.canTouchEfiVariables = true;
    initrd.availableKernelModules = [
      "xhci_pci"
      "virtio_scsi"
    ];
    binfmt.emulatedSystems = [ "x86_64-linux" ];
  };
  home-manager.users.toyvo.programs.beets.enable = lib.mkForce false;
  networking = {
    hostName = "oracle-cloud-nixos";
    # knot.toyvo.dev: do NOT pin in extraHosts. A hosts pin is
    # protocol-blind — it also hijacked the HTTPS fetch path
    # (tangled.org 307-redirects git-upload-pack to knot.toyvo.dev:443,
    # where the nas's NetBird IP has no listener; Traefik terminates
    # 443 on the router/LAN path). The NetBird-IP pin now lives only in
    # SSH (programs.ssh HostName in ./home.nix), where it belongs:
    # Cloudflare-proxied DNS can't carry git-over-SSH pushes.
    firewall = {
      allowedTCPPorts = [
        443
        # gmod
        27015
      ];
      allowedUDPPorts = [
        53
        443
        # gmod
        27015
        27005
      ];
    };
  };
  nixcfg = {
    nix.enable = true;
    security.enable = true;
    home-manager.enable = true;
    networking.enable = true;
    system.enable = true;
    boot.enable = true;
  };
  environment.systemPackages = with pkgs; [
    packwiz
  ];
  services = {
    openssh = {
      enable = true;
      settings.PasswordAuthentication = false;
    };
    monitoring.enable = true;
    caddy = {
      enable = true;
      email = "collin@diekvoss.com";
      globalConfig = ''
        servers {
          metrics
        }
      '';
      virtualHosts."cloud.toyvo.dev" = {
        useACMEHost = "cloud.toyvo.dev";
        # Proxy to the terraria container's TShock REST API
        extraConfig = "reverse_proxy http://10.200.1.6:7878";
      };
    };
  };
  security = {
    acme = {
      acceptTerms = true;
      certs."cloud.toyvo.dev" = {
        email = "collin@diekvoss.com";
        dnsProvider = "cloudflare";
        credentialFiles = {
          "CF_DNS_API_TOKEN_FILE" = config.services.secretspec.secrets.CLOUDFLARE_W_DNS_R_ZONE_TOKEN.path;
        };
      };
    };
    sudo.extraConfig = ''
      %wheel ALL=(ALL) NOPASSWD: /run/current-system/sw/bin/nixos-container *
      %wheel ALL=(ALL) NOPASSWD: /run/current-system/sw/bin/journalctl *
      %wheel ALL=(ALL) NOPASSWD: /run/current-system/sw/bin/systemctl status *
    '';
  };
  nixcfg.containers = {
    minecraft = {
      enable = true;
      natInterface = "enp0s6";
      stateDir = "/var/lib/minecraft";
      settings = {
        declarative = false;
        package = (pkgs.callPackage ../../pkgs/papermcServers { }).papermc-26_1_2;
        jvmOpts = "-Xms10G -Xmx10G -XX:+AlwaysPreTouch -XX:+DisableExplicitGC -XX:+ParallelRefProcEnabled -XX:+PerfDisableSharedMem -XX:+UnlockExperimentalVMOptions -XX:+UseG1GC -XX:G1HeapRegionSize=8M -XX:G1HeapWastePercent=5 -XX:G1MaxNewSizePercent=40 -XX:G1MixedGCCountTarget=4 -XX:G1MixedGCLiveThresholdPercent=90 -XX:G1NewSizePercent=30 -XX:G1RSetUpdatingPauseTimePercent=5 -XX:G1ReservePercent=20 -XX:InitiatingHeapOccupancyPercent=15 -XX:MaxGCPauseMillis=200 -XX:MaxTenuringThreshold=1 -XX:SurvivorRatio=32";
        lazymc = {
          enable = true;
          config = {
            public = {
              protocol = 775;
              version = "26.1.2";
            };
            rcon.randomize_password = true;
          };
        };
      };
    };
    vintagestory = {
      enable = true;
      natInterface = "enp0s6";
      stateDir = "/var/lib/vintagestory";
    };
    terraria = {
      enable = true;
      natInterface = "enp0s6";
      stateDir = "/var/lib/terraria";
      worldPath = "/var/lib/terraria/world.wld";
      autoCreatedWorldSize = "large";
      maxPlayers = 8;
    };
  };
  # NetBird cloud (replaces manual WireGuard).
  nixcfg.netbird.enable = true;
  # Provision secrets from Proton Pass at runtime (Protectli/nas pattern).
  # sops retained as instant rollback during the pilot. NOTE: the Proton
  # Pass PAT is NOT in sops — imperative per-machine file at
  # /var/lib/secretspec/proton-pass-pat (0600 root), like the age key.
  services.secretspec = {
    enable = true;
    manifest = pkgs.writeText "oracle-secretspec.toml" (builtins.readFile ./secretspec.toml);
    profile = "default";
    buildFeatures = [ "cli" ];
    extraPackages = [ pkgs.proton-pass-cli ];
    useSystemdActivation = true;
  };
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
  users.users.caddy.extraGroups = [ "acme" ];
  nixcfg.users.toyvo.enable = true;
  disko.devices.disk.sda = {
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
