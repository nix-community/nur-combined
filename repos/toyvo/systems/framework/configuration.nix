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
    ../../modules/nixos/network/networking.nix
    ../../modules/nixos/system.nix
    ../../modules/nixos/k3s/default.nix
    ../../modules/nixos/network/netbird.nix
    ../../modules/nixos/nix-ld.nix
    ../../modules/nixos/desktop/gaming.nix
    ../../modules/nixos/desktop/cosmic.nix
    ../../modules/nixos/services/llama-server.nix
    inputs.catppuccin.nixosModules.catppuccin
    inputs.disko.nixosModules.disko
    inputs.home-manager.nixosModules.default
    inputs.nix-index-database.nixosModules.nix-index
    inputs.nixpkgs-unstable.nixosModules.notDetected
    inputs.nur.modules.nixos.default
    inputs.secretspec.nixosModules.default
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
  environment.systemPackages = [
    # rust-bin (rust-toolchain.toml toolchain) lives in rust-overlay, which
    # the system pkgs set doesn't include — extend just for this package.
    (
      (import inputs.nixos-unstable {
        inherit system;
        overlays = [ inputs.rust-overlay.overlays.default ];
        config.allowUnfree = true;
      }).callPackage
        ../../pkgs/irori
        { }
    )
  ];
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
    # Backend: Vulkan (module default `pkgs.llama-cpp-vulkan`).
    # Backend verdict 2026-12-03 (Inkling-2-Mini UD-IQ4_XS, pp512/tg128):
    # Vulkan 555/39.6 vs ROCm 488/29.7 — Vulkan wins decode on this MoE
    # (small active params change the bottleneck vs dense Qwen, where ROCm
    # won). Caveling Q4_K_M: Vulkan 508/32.4 vs ROCm 556/24.2 (same story).
    # If ROCm ever needs a retry: package = unstablePkgs.llama-cpp-rocm;.
    port = 9931;
    # 32768 for real pi sessions: KV ~2GB fits VRAM with headroom now
    # (24GB UMA: K_M 14.4 + KV 2 + rs 0.6 + compute ~0.5 = ~17.5GB).
    # null: context comes from the presets below (a CLI -c would override
    # them). [*] keeps 32768 for the other models; Qwen4 sets 524288.
    contextSize = 262144;
    modelsPreset = pkgs.writeText "llama-models.ini" ''
      version = 1

      [*]
      ctx-size = 262144

      ; Muse Glimmer 1.5 30B Uncensored Q4_K_M (AtomicChat, 16.94GB,
      ; dense 30B finetune) + AtomicChat DFlash drafter (Q4_0, 1.57GB).
      ; Same recipe benched 2026-12-28 on the Unsloth UD-Q4_K_XL build
      ; (plain tg128 14.4 t/s, draft-dflash ~25 t/s; ROCm tied within
      ; noise so the router stays Vulkan). KV q8_0: q4_0 measured
      ; identical speed and only 0.7GB less at 200k ctx.
      [Muse-Glimmer-1.5-30B-Uncensored-Q4_K_M]
      ctx-size = 262144
      cache-type-k = q8_0
      cache-type-v = q8_0
      spec-type = draft-dflash
      model-draft = /var/lib/llama-models/dflash-Muse-Glimmer-1.5-30B-Q4_0.gguf
      load-mode = mmap
      lazy-mode = on
      temp = 1.0
      top-p = 0.95
      top-k = 64
      min-p = 0.0
    '';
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
      # Router default keeps up to 4 models resident; on a 26GiB GTT
      # box that OOMs when pi switches between the big GGUFs. Evict LRU.
      "--models-max"
      "1"
      "-fa"
      "1"
      # NOTE: --load-mode none (resident) removed 2026-11-21: it pulls the
      # file's bundled-but-unused MTP tensors (~335MB) into the device
      # buffer, pushing 15.44GB -> 15.77GB and OOMing 16GB VRAM. mmap stays.
      # Draft model comes from the preset (model-draft), not extraArgs.
    ];
    openFirewall = true;
  };

  boot.kernelParams = [
    # 26GiB GPU-addressable (of 30GiB): Glimmer Uncensored Q4_K_M
    # (~16.9GB) + drafter (~1.6GB) + q8_0 KV at 262k ctx (~1.8GB est.).
    # reservation; was 5242880 (20GiB).
    "ttm.pages_limit=6815744"
    "ttm.page_pool_size=6815744"
    "amd_iommu=off"
  ];
  zramSwap.enable = true;

  # powersave starves the CPU-side attention (KV lives in system RAM).
  powerManagement.cpuFreqGovernor = "performance";

  # Prefetch the GGUFs once (skip if present). HF_TOKEN is read from the
  # runtime environment only for gated repos — never baked into the store.
  # 2026-12-28: Glimmer Uncensored is the only router model; Qwen3.8,
  # Qwen4, Inkling, Caveling and the Unsloth Glimmer build are purged
  # below so the router stops listing them.
  systemd.services.llama-model-fetch = {
    description = "Prefetch Glimmer GGUFs for llama-server";
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    before = [ "llama-server.service" ];
    wantedBy = [ "multi-user.target" ];
    script = ''
      set -eu
      mkdir -p /var/lib/llama-models
      # Retired models purged so the router stops listing them:
      # Qwen3.8, Qwen4, Inkling, Caveling, Unsloth Glimmer build.
      rm -f /var/lib/llama-models/Qwen3.8-27B-UD-Q4_K_XL.gguf
      rm -f /var/lib/llama-models/Qwen3.8-27B-UD-IQ4_XS.gguf
      rm -f /var/lib/llama-models/Qwen3.8-27B-UD-Q4_K_M.gguf
      rm -rf /var/lib/llama-models/MTP
      rm -rf /var/lib/llama-models/Qwen4-35B-A3B-UD-IQ4_XS
      rm -f /var/lib/llama-models/Inkling-2-Mini-UD-IQ4_XS.gguf
      rm -f /var/lib/llama-models/Caveling-2-Mini-Q4_K_M.gguf
      rm -f /var/lib/llama-models/Muse-Glimmer-1.5-30B-UD-Q4_K_XL.gguf
      rm -f /var/lib/llama-models/dflash-Muse-Glimmer-1.5-30B-Q4_K_M.gguf
      # Muse Glimmer 1.5 30B Uncensored Q4_K_M (16.94GB) + AtomicChat
      # DFlash drafter Q4_0 (1.57GB). The router hides the draft file
      # from the model list. Text-only: no mmproj.
      g=/var/lib/llama-models/Muse-Glimmer-1.5-30B-Uncensored-Q4_K_M.gguf
      if [ ! -f "$g" ]; then
        ${pkgs.curl}/bin/curl -L -C - -o "$g.tmp" "https://huggingface.co/AtomicChat/Muse-Glimmer-1.5-30B-Uncensored-GGUF/resolve/main/Muse-Glimmer-1.5-30B-Uncensored-Q4_K_M.gguf"
        mv "$g.tmp" "$g"
      fi
      df=/var/lib/llama-models/dflash-Muse-Glimmer-1.5-30B-Q4_0.gguf
      if [ ! -f "$df" ]; then
        ${pkgs.curl}/bin/curl -L -C - -o "$df.tmp" "https://huggingface.co/AtomicChat/Muse-Glimmer-1.5-30B-Uncensored-GGUF/resolve/main/dflash-Muse-Glimmer-1.5-30B-Q4_0.gguf"
        mv "$df.tmp" "$df"
      fi
      chown -R llama:llama /var/lib/llama-models
    '';
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
  };

  services.openssh.enable = true;
  # Provision k3s-token from Proton Pass at runtime (Protectli/nas
  # pattern). The Proton Pass PAT lives in an imperative per-machine
  # file at /var/lib/secretspec/proton-pass-pat (0600 root), like the age key.
  services.secretspec = {
    enable = true;
    # Dedicated per-host manifest via writeText (closure-safe; see nas).
    manifest = pkgs.writeText "framework-secretspec.toml" (builtins.readFile ./secretspec.toml);
    profile = "default";
    buildFeatures = [ "cli" ];
    extraPackages = [ pkgs.proton-pass-cli ];
    useSystemdActivation = true;
  };
  # Order k3s after the secretspec refresh and restart it on token change.
  services.secretspec.secrets.K3S_TOKEN.units = [ "k3s.service" ];
  # The PAT re-login needs working DNS/network to Proton Pass, which a
  # boot/switch may not have yet: order after network-online, retry the
  # login (shared script), and restart on failure so a recovered
  # PAT/DNS self-heals without a manual restart.
  systemd.services.secretspec.after = [ "network-online.target" ];
  systemd.services.secretspec.wants = [ "network-online.target" ];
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
    Restart = "on-failure";
    RestartSec = "30s";
    # Lazy PAT renewal (2h sessions): check validity, login only if expired.
    ExecStartPre = toString (import ../../lib/secretspec-protonpass-login.nix { inherit pkgs; });
  };
  systemd.tmpfiles.rules = [
    "d /var/lib/secretspec/pass-session 0700 root root -"
    "d /var/lib/secretspec/home 0700 root root -"
  ];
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
