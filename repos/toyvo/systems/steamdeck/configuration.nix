{
  ekaPkgs,
  config,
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
    ../../modules/os/podman.nix
    ../../modules/os/users/toyvo.nix
    ../../modules/nixos/ids.nix
    ../../modules/nixos/boot.nix
    ../../modules/nixos/network/networking.nix
    ../../modules/nixos/system.nix
    ../../modules/nixos/nix-ld.nix
    ../../modules/nixos/podman.nix
    ../../modules/nixos/desktop/gaming.nix
    ../../modules/nixos/desktop/kanata.nix
    ../../modules/nixos/desktop/cosmic.nix
    inputs.jovian.nixosModules.jovian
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
  hardware.cpu.amd.updateMicrocode = true;
  hardware.bluetooth.enable = true;
  networking.hostName = "steamdeck-nixos";
  boot = {
    loader.systemd-boot.enable = true;
    loader.efi.canTouchEfiVariables = true;
    initrd.availableKernelModules = [
      "nvme"
      "xhci_pci"
      "usbhid"
      "usb_storage"
      "sd_mod"
      "sdhci_pci"
    ];
    kernelModules = [ "kvm-amd" ];
  };
  # Remote building on the nas: kernel (Jovian/Valve) builds take hours
  # locally and aren't on cache.nixos.org. Non-mandatory builder, so an
  # unreachable nas (travel) falls back to local builds; at home the
  # speedFactor makes the scheduler prefer the nas. Private builder key
  # is delivered by the system-level secretspec below (root-owned;
  # `sshKey` above points at its resolved path).
  nix = {
    distributedBuilds = true;
    buildMachines = [
      {
        hostName = "nix-remote-builder@${homelab.nas.ip}:2222";
        sshKey = config.services.secretspec.secrets.SSH_NIX_REMOTE_BUILDER_AUTH_MLDSA44_ED25519.path;
        protocol = "ssh-ng";
        system = "x86_64-linux";
        maxJobs = 16;
        speedFactor = 2;
        supportedFeatures = [
          "big-parallel"
          "kvm"
          "nixos-test"
          "benchmark"
        ];
        mandatoryFeatures = [ ];
      }
    ];
    settings.builders-use-substitutes = true;
  };
  programs.ssh.knownHosts."[${homelab.nas.ip}]:2222".publicKey =
    homelab.publicKeys."ssh_host_nas_mldsa44_ed25519_key.pub";
  # System-level secretspec (mirrors nas/Protectli): delivers the nix
  # remote-builder private key to the root nix daemon. PAT is the
  # imperative per-machine file /var/lib/secretspec/proton-pass-pat
  # (0600 root, provisioned by hand — never in git/store). Dedicated
  # per-host manifest (only the builder key): the root manifest would
  # put ~90 declarations into the plan as required secrets. writeText
  # keeps the manifest in the toplevel closure (Protectli lesson).
  services.secretspec = {
    enable = true;
    manifest = pkgs.writeText "steamdeck-secretspec.toml" (builtins.readFile ./secretspec.toml);
    profile = "default";
    buildFeatures = [ "cli" ];
    extraPackages = [ pkgs.proton-pass-cli ];
    useSystemdActivation = true;
    secrets.SSH_NIX_REMOTE_BUILDER_AUTH_MLDSA44_ED25519.mode = "0400";
  };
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
      # Lazy PAT renewal (sessions expire after ~2h); warn-and-continue
      # so a failed login falls back to the encrypted cache.
      ExecStartPre = toString (
        pkgs.writeShellScript "secretspec-protonpass-login" ''
          if ${pkgs.proton-pass-cli}/bin/pass-cli info >/dev/null 2>&1; then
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
          ${pkgs.proton-pass-cli}/bin/pass-cli logout --force >/dev/null 2>&1 || true
          ${pkgs.proton-pass-cli}/bin/pass-cli login || echo "secretspec: WARNING pass-cli login failed; refresh will fall back to encrypted cache" >&2
          exit 0
        ''
      );
    };
  };
  systemd.tmpfiles.rules = [
    "d /var/lib/secretspec/pass-session 0700 root root -"
    "d /var/lib/secretspec/home 0700 root root -"
  ];
  nixcfg = {
    nix.enable = true;
    security.enable = true;
    home-manager.enable = true;
    networking.enable = true;
    system.enable = true;
    boot.enable = true;
    nix-ld.enable = true;
    gui.enable = true;
    dev.enable = true;
    gaming.enable = true;
  };
  nixcfg.users.toyvo.enable = true;
  services = {
    openssh.enable = true;
    desktopManager.cosmic.enable = true;
    displayManager.cosmic-greeter.enable = lib.mkForce false;
    kanata.enable = lib.mkForce false;
  };
  jovian = {
    devices.steamdeck.enable = true;
    steam.enable = true;
    steam.autoStart = true;
    steam.user = "toyvo";
    steam.desktopSession = "cosmic";
  };
  environment.systemPackages = with pkgs; [
    maliit-keyboard
    pwvucontrol
  ];
  disko.devices.disk = {
    nvme0n1 = {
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
    mmcblk0 = {
      type = "disk";
      device = "/dev/mmcblk0";
      content = {
        type = "gpt";
        partitions = {
          pool = {
            size = "100%";
            content = {
              type = "btrfs";
              extraArgs = [
                "-f"
                "-L"
                "POOL"
              ];
              mountpoint = "/mnt/POOL";
              mountOptions = [
                "autodefrag"
                "compress-force=zstd"
                "compress=zstd"
                "lazytime"
                "noatime"
                "nofail"
                "space_cache=v2"
                "ssd_spread"
              ];
            };
          };
        };
      };
    };
  };
}
