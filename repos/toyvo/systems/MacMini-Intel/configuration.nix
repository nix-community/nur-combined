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
    ../../modules/nixos/k3s.nix
    ../../modules/nixos/netbird.nix
    inputs.catppuccin.nixosModules.catppuccin
    inputs.disko.nixosModules.disko
    inputs.home-manager.nixosModules.default
    inputs.nix-index-database.nixosModules.nix-index
    inputs.nixpkgs-unstable.nixosModules.notDetected
    inputs.nur.modules.nixos.default
    inputs.sops-nix.nixosModules.sops
    inputs.secretspec.nixosModules.default
  ];

  # Mainline kernel, and the nixos-hardware apple-t2 module is deliberately
  # not imported: its pinned t2linux patchset no longer applies to linux_6_18
  # (4001-asahi-trackpad.patch fails on drivers/hid/hid-magicmouse.c), and a
  # headless Mac Mini doesn't need apple-bce (internal keyboard/trackpad and
  # audio) — USB peripherals use the stock drivers. Re-importing the module
  # would also be required to use hardware.apple-t2.firmware (WiFi/BT
  # firmware; the drivers themselves, brcmfmac/btusb, are mainline).
  boot.kernelPackages = lib.mkForce pkgs.linuxPackages;
  # Kernel parameters previously contributed by the apple-t2 module,
  # kept so boot behavior is unchanged.
  boot.kernelParams = [
    "intel_iommu=on"
    "iommu=pt"
    "pm_async=off"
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
  hardware.cpu.intel.updateMicrocode = true;
  networking = {
    hostName = "MacMini-Intel-NixOS";
  };
  boot = {
    loader.systemd-boot.enable = true;
    loader.efi.canTouchEfiVariables = true;
    initrd.availableKernelModules = [
      "xhci_pci"
      "nvme"
      "usbhid"
      "usb_storage"
      "sd_mod"
    ];
    kernelModules = [ "kvm-intel" ];
  };
  nixcfg.users.toyvo.enable = true;
  nixcfg = {
    # NetBird cloud (replaces manual WireGuard).
    netbird.enable = true;
    k3s = {
      enable = true;
      role = "server";
      traefik.enable = true;
      clusterInit = false;
      serverAddr = "https://10.1.0.3:6443";
      tokenFile = config.services.secretspec.secrets.K3S_TOKEN.path;
      # kube-router iptables netpol panics (`cmp sreg undef`) verifying
      # FORWARD rules against the nft-owned chain (see nas for the full
      # story). No NetworkPolicy resources exist cluster-wide.
      extraFlags = [ "--disable-network-policy" ];
      extraSANs = [
        "10.1.0.12"
        "MacMini-Intel-NixOS"
      ];
    };
    nix.enable = true;
    security.enable = true;
    home-manager.enable = true;
    networking.enable = true;
    system.enable = true;
    boot.enable = true;
  };
  catppuccin = {
    enable = true;
    autoEnable = true;
  };
  services.openssh.enable = true;
  sops.secrets."k3s-token" = { };
  # Provision k3s-token from Proton Pass at runtime (Protectli/nas
  # pattern). sops secret retained as instant rollback during the pilot.
  # NOTE: the Proton Pass PAT is NOT in sops — imperative per-machine file
  # at /var/lib/secretspec/proton-pass-pat (0600 root), like the age key.
  services.secretspec = {
    enable = true;
    manifest = pkgs.writeText "macmini-intel-secretspec.toml" (builtins.readFile ./secretspec.toml);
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
  environment.systemPackages = with pkgs; [
    signal-cli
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
