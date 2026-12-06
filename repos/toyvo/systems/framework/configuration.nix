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
    ../../modules/nixos/nix-ld.nix
    ../../modules/nixos/gaming.nix
    ../../modules/nixos/services/desktopManager/cosmic.nix
    ../../modules/nixos/llama-server.nix
    inputs.catppuccin.nixosModules.catppuccin
    inputs.disko.nixosModules.disko
    inputs.home-manager.nixosModules.default
    inputs.nix-index-database.nixosModules.nix-index
    inputs.nixpkgs-unstable.nixosModules.notDetected
    inputs.nur.modules.nixos.default
    inputs.sops-nix.nixosModules.sops
    inputs.nixos-hardware.nixosModules.framework-desktop-amd-ai-max-300-series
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
  hardware.cpu.amd.updateMicrocode = true;
  users.users.toyvo.extraGroups = [
    "render"
    "video"
  ];
  boot.kernelPackages = pkgs.linuxPackages_latest;
  networking = {
    hostName = "framework";
  };
  boot = {
    loader.systemd-boot.enable = true;
    loader.efi.canTouchEfiVariables = true;
    initrd.availableKernelModules = [
      "nvme"
      "xhci_pci"
      "thunderbolt"
      "usbhid"
      "usb_storage"
      "sd_mod"
    ];
    kernelModules = [
      "kvm-amd"
      "amdgpu"
    ];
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
      tokenFile = config.sops.secrets."k3s-token".path;
      extraSANs = [
        "10.1.0.17"
        "framework"
      ];
    };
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
  catppuccin = {
    enable = true;
    autoEnable = true;
  };
  services.llama-server = {
    enable = true;
    # Backend: ROCm (allocates weights out of GTT/shared RAM; Vulkan is
    # hard-capped at the 512MB BIOS VRAM carve-out and device-loses on a
    # 17GB model). If ROCm misdetects gfx1151, set environment = {
    # HSA_OVERRIDE_GFX_VERSION = "11.5.1"; } below.
    # Backend verdict 2026-11-21: Vulkan tried (community-recommended) but
    # lost on both axes vs ROCm here (prefill 88->39, decode 9.5->9.1) with
    # FA falling back to CPU either way. ROCm stays.
    package = unstablePkgs.llama-cpp-rocm;
    port = 9931;
    # 32768 for real pi sessions: KV ~2GB fits VRAM with headroom now
    # (24GB UMA: K_M 14.4 + KV 2 + rs 0.6 + compute ~0.5 = ~17.5GB).
    contextSize = 32768;
    # Full offload retry now that BIOS UMA is 16GB (was 512MB when the
    # 15.4GB ROCm buffer failed to place). Falls back to 32 on OOM.
    gpuLayers = "all";
    # KV cache (512MB+ at -c 8192) can't fit in VRAM next to 15.4GB of
    # weights; keep it in system RAM. Weights stay fully on GPU.
    # Thread the CPU side (KV lives in system RAM): 14 workers leaves
    # headroom for the OS, router, and k3s on this box.
    # Strix Halo recipe (strix-halo-toolboxes): flash attention + resident
    # loading. Q4_K_M (~14.4GB weights) leaves room for the 0.5GB KV cache
    # in 16GB VRAM, so KV goes back to GPU and -fa can engage.
    extraArgs = [
      "--threads"
      "14"
      "--threads-batch"
      "14"
      # Single-user box: 1 slot instead of 4. Slot-scoped caches (KV, MTP
      # recurrent state) shrink ~4x — the 2.3GB rs cache then fits in VRAM.
      "--parallel"
      "1"
      "-fa"
      "1"
      # NOTE: --load-mode none (resident) removed 2026-11-21: it pulls the
      # file's bundled-but-unused MTP tensors (~335MB) into the device
      # buffer, pushing 15.44GB -> 15.77GB and OOMing 16GB VRAM. mmap stays.
      # MTP speculative decoding: draft-mtp on XL grew the target buffer
      # 15.44GB -> 15.77GB (embedded nextn) and OOMed. Q4_K_M leaves ~1GB
      # headroom, so re-testing with the head pinned to CPU.
      "--model-draft"
      "/var/lib/llama-models/MTP/mtp-Qwen3.8-27B-Q4_0.gguf"
      "--spec-type"
      "draft-mtp"
      "--override-tensor-draft"
      ".*=CPU"
    ];
    openFirewall = true;
  };

  boot.kernelParams = [
    "ttm.pages_limit=5242880"
    "ttm.page_pool_size=5242880"
    "amd_iommu=off"
  ];
  zramSwap.enable = true;

  # powersave starves the CPU-side attention (KV lives in system RAM).
  powerManagement.cpuFreqGovernor = "performance";

  # Prefetch the GGUF once (skip if present). HF_TOKEN is read from the
  # runtime environment only for gated repos — never baked into the store.
  systemd.services.llama-model-fetch = {
    description = "Prefetch Qwen3.8-27B GGUF for llama-server";
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    before = [ "llama-server.service" ];
    wantedBy = [ "multi-user.target" ];
    script = ''
      set -eu
      mkdir -p /var/lib/llama-models
      f=/var/lib/llama-models/Qwen3.8-27B-UD-Q4_K_XL.gguf
      if [ ! -f "$f" ]; then
        args=(-L -o "$f.tmp" https://huggingface.co/unsloth/Qwen3.8-27B-GGUF/resolve/main/Qwen3.8-27B-UD-Q4_K_XL.gguf)
        if [ -n "''${HF_TOKEN:-}" ]; then args=(-H "Authorization: Bearer $HF_TOKEN" "''${args[@]}"); fi
        ${pkgs.curl}/bin/curl "''${args[@]}"
        mv "$f.tmp" "$f"
      fi
      # IQ4_XS (14.35GB file, ~12.5GB buf): leaves room for KV + MTP rs
      # cache fully on GPU. Quality a notch under Q4_K_M; speed first.
      q=/var/lib/llama-models/Qwen3.8-27B-UD-IQ4_XS.gguf
      if [ ! -f "$q" ]; then
        args=(-L -o "$q.tmp" https://huggingface.co/unsloth/Qwen3.8-27B-GGUF/resolve/main/Qwen3.8-27B-UD-IQ4_XS.gguf)
        if [ -n "''${HF_TOKEN:-}" ]; then args=(-H "Authorization: Bearer $HF_TOKEN" "''${args[@]}"); fi
        ${pkgs.curl}/bin/curl "''${args[@]}"
        mv "$q.tmp" "$q"
      fi
      q=/var/lib/llama-models/Qwen3.8-27B-UD-Q4_K_M.gguf
      if [ ! -f "$q" ]; then
        args=(-L -o "$q.tmp" https://huggingface.co/unsloth/Qwen3.8-27B-GGUF/resolve/main/Qwen3.8-27B-UD-Q4_K_M.gguf)
        if [ -n "''${HF_TOKEN:-}" ]; then args=(-H "Authorization: Bearer $HF_TOKEN" "''${args[@]}"); fi
        ${pkgs.curl}/bin/curl "''${args[@]}"
        mv "$q.tmp" "$q"
      fi
      mkdir -p /var/lib/llama-models/MTP
      m=/var/lib/llama-models/MTP/mtp-Qwen3.8-27B-Q4_0.gguf
      if [ ! -f "$m" ]; then
        args=(-L -o "$m.tmp" https://huggingface.co/unsloth/Qwen3.8-27B-GGUF/resolve/main/MTP/mtp-Qwen3.8-27B-Q4_0.gguf)
        if [ -n "''${HF_TOKEN:-}" ]; then args=(-H "Authorization: Bearer $HF_TOKEN" "''${args[@]}"); fi
        ${pkgs.curl}/bin/curl "''${args[@]}"
        mv "$m.tmp" "$m"
      fi
      chown -R llama:llama /var/lib/llama-models
    '';
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
  };

  services.openssh.enable = true;
  sops.secrets."k3s-token" = { };
  # Living-room TV: no password on reboot or idle timeout.
  services.displayManager.autoLogin.enable = true;
  services.displayManager.autoLogin.user = "toyvo";
  # COSMIC locks the screen shortly after blanking (logind lock-session),
  # so disabling screen-off also disables auto-lock. Suspend would also
  # demand a password on resume — disable all three idle timers.
  home-manager.users.toyvo.xdg.configFile = {
    "cosmic/com.system76.CosmicIdle/v1/screen_off_time".text = "None";
    "cosmic/com.system76.CosmicIdle/v1/suspend_on_ac_time".text = "None";
    "cosmic/com.system76.CosmicIdle/v1/suspend_on_battery_time".text = "None";
  };
  services.desktopManager.cosmic.enable = true;
  services.xserver.videoDrivers = [ "amdgpu" ];
  hardware.graphics = {
    enable = true;
    enable32Bit = true;
  };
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
