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
    contextSize = 200000;
    modelsPreset = pkgs.writeText "llama-models.ini" ''
      version = 1

      [*]
      ctx-size = 200000

      ; Qwen4-35B-A3B UD-IQ4_XS for pi at ~500k. Weights ~20.5GB on GPU,
      ; 11.5GB engram table stays mmapped on NVMe (lazy). Only 10 of 40
      ; layers carry a regular KV cache, so q8_0 KV at 512k is est. ~4GB
      ; (unverified; measure). MTP head ships inside the GGUF.
      [Qwen4-35B-A3B-UD-IQ4_XS]
      ctx-size = 200000
      cache-type-k = q8_0
      cache-type-v = q8_0
      spec-type = draft-mtp
      spec-draft-n-max = 2
      load-mode = mmap
      lazy-mode = on
      override-tensor = per_layer_token_embd=CPU
      temp = 1.0
      top-p = 0.95
      top-k = 20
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
      "-fa"
      "1"
      # NOTE: --load-mode none (resident) removed 2026-11-21: it pulls the
      # file's bundled-but-unused MTP tensors (~335MB) into the device
      # buffer, pushing 15.44GB -> 15.77GB and OOMing 16GB VRAM. mmap stays.
      # No --model-draft: neither Mini GGUF ships an MTP draft head
      # (Qwen-only setup, removed with the Qwen models 2026-12-03).
    ];
    openFirewall = true;
  };

  boot.kernelParams = [
    # 26GiB GPU-addressable (of 30GiB): Qwen4-35B-A3B UD-IQ4_XS (~20.5GB
    # on-GPU weights) + q8_0 KV at 500k ctx (~4GB est.). Limit only, not a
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
  # 2026-12-03: Qwen retired for Inkling-2-Mini UD-IQ4_XS + Caveling Q4_K_M
  # (both fit 20GB VRAM one-at-a-time; router loads on demand). Old Qwen
  # files are purged below so the router stops listing them.
  systemd.services.llama-model-fetch = {
    description = "Prefetch Inkling/Caveling GGUFs for llama-server";
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    before = [ "llama-server.service" ];
    wantedBy = [ "multi-user.target" ];
    script = ''
      set -eu
      mkdir -p /var/lib/llama-models
      # Retired 2026-12-03: purge Qwen files + MTP draft so the router
      # stops listing them (frees ~45GB in /var/lib/llama-models).
      rm -f /var/lib/llama-models/Qwen3.8-27B-UD-Q4_K_XL.gguf
      rm -f /var/lib/llama-models/Qwen3.8-27B-UD-IQ4_XS.gguf
      rm -f /var/lib/llama-models/Qwen3.8-27B-UD-Q4_K_M.gguf
      rm -rf /var/lib/llama-models/MTP
      # Inkling-2-Mini UD-IQ4_XS (14.65GB): quality sweet spot, 97.7% top-1.
      f=/var/lib/llama-models/Inkling-2-Mini-UD-IQ4_XS.gguf
      if [ ! -f "$f" ]; then
        args=(-L -o "$f.tmp" https://huggingface.co/unsloth/Inkling-2-Mini-GGUF/resolve/main/Inkling-2-Mini-UD-IQ4_XS.gguf)
        if [ -n "''${HF_TOKEN:-}" ]; then args=(-H "Authorization: Bearer $HF_TOKEN" "''${args[@]}"); fi
        ${pkgs.curl}/bin/curl "''${args[@]}"
        mv "$f.tmp" "$f"
      fi
      # Caveling-2-mini Q4_K_M (17.13GB): reasoning-efficiency finetune.
      q=/var/lib/llama-models/Caveling-2-Mini-Q4_K_M.gguf
      if [ ! -f "$q" ]; then
        args=(-L -o "$q.tmp" https://huggingface.co/caveman-so/caveling-2-mini-GGUF/resolve/main/Caveling-2-Mini-Q4_K_M.gguf)
        if [ -n "''${HF_TOKEN:-}" ]; then args=(-H "Authorization: Bearer $HF_TOKEN" "''${args[@]}"); fi
        ${pkgs.curl}/bin/curl "''${args[@]}"
        mv "$q.tmp" "$q"
      fi
      # Qwen4-35B-A3B UD-IQ4_XS (32GB, 2 shards): router wants sharded GGUFs
      # in a per-model subdir named like the preset section. Shard 2 is the
      # 11.5GB engram table (mmapped, not GPU-resident). -C - resumes.
      d=/var/lib/llama-models/Qwen4-35B-A3B-UD-IQ4_XS
      mkdir -p "$d"
      for n in 1 2; do
        s=Qwen4-35B-A3B-UD-IQ4_XS-0000$n-of-00002.gguf
        if [ ! -f "$d/$s" ]; then
          args=(-L -C - -o "$d/$s.tmp" "https://huggingface.co/unsloth/Qwen4-35B-A3B-GGUF/resolve/main/UD-IQ4_XS/$s")
          if [ -n "''${HF_TOKEN:-}" ]; then args=(-H "Authorization: Bearer $HF_TOKEN" "''${args[@]}"); fi
          ${pkgs.curl}/bin/curl "''${args[@]}"
          mv "$d/$s.tmp" "$d/$s"
        fi
      done
      chown -R llama:llama /var/lib/llama-models
    '';
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
  };

  services.openssh.enable = true;
  sops.secrets."k3s-token" = { };
  # Provision k3s-token from Proton Pass at runtime (Protectli/nas
  # pattern). sops secret retained as instant rollback during the pilot.
  # NOTE: the Proton Pass PAT is NOT in sops — imperative per-machine file
  # at /var/lib/secretspec/proton-pass-pat (0600 root), like the age key.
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
