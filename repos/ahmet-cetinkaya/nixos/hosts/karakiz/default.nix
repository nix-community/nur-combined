{...}: {
  imports = [
    ./hardware-configuration.nix
    # Core
    ../../modules/core/bluetooth.nix
    ../../modules/core/boot.nix
    ../../modules/core/cachyos.nix
    ../../modules/core/dpi.nix
    ../../modules/core/flatpak.nix
    ../../modules/core/fonts.nix
    ../../modules/core/locale.nix
    ../../modules/core/network.nix
    ../../modules/core/nvidia.nix
    ../../modules/core/nix.nix
    ../../modules/core/plasma.nix
    ../../modules/core/printing.nix
    ../../modules/core/sound.nix
    ../../modules/core/swap.nix
    ../../modules/core/system.nix
    ../../modules/core/users.nix
    # Apps
    # Development
    ../../modules/apps/development/default.nix
    ../../modules/apps/development/git-signing.nix
    ../../modules/apps/development/vscode.nix
    ../../modules/apps/development/zed.nix
    ## Languages
    ../../modules/apps/development/c-cpp.nix
    ../../modules/apps/development/dotnet.nix
    ../../modules/apps/development/go.nix
    ../../modules/apps/development/java.nix
    ../../modules/apps/development/javascript.nix
    ../../modules/apps/development/python.nix
    ../../modules/apps/development/rust.nix
    ## Frameworks
    ../../modules/apps/development/flutter.nix
    ## Game Development
    ../../modules/apps/development/godot.nix
    # Games
    ../../modules/apps/games.nix
    # AI/ML
    ../../modules/apps/ai/default.nix
    (import ../../modules/apps/ai/ollama.nix {cudaSupport = true;})
    (import ../../modules/apps/ai/llama-cpp.nix {cudaSupport = true;}) # CUDA backend for the RTX 4080 SUPER.
    ../../modules/apps/ai/whisper.nix
    # Document Conversion
    ../../modules/apps/document-conversion.nix
    # Graphics
    ../../modules/apps/graphics.nix
    # Internet
    ../../modules/apps/internet.nix
    # Multimedia
    ../../modules/apps/multimedia.nix
    # Productivity
    ../../modules/apps/productivity.nix
    # Utilities
    ../../modules/apps/utilities/default.nix
    ../../modules/apps/utilities/konsave.nix
    ../../modules/apps/utilities/nixos-scripts.nix
    ../../modules/apps/utilities/wine.nix
    ../../modules/apps/utilities/zsh.nix
    # Virtualization
    ../../modules/apps/utilities/containers.nix
    ../../modules/apps/utilities/qemu.nix
    # Work
    ../../modules/apps/work/insurup.nix
  ];

  networking.hostName = "karakiz";

  # Allow unfree packages (NVIDIA drivers, etc.)
  nixpkgs.config.allowUnfree = true;

  # CUDA is scoped, NOT global. Setting nixpkgs.config.cudaSupport = true
  # here would pull unrelated packages (firefox, thunderbird, opencv, ...)
  # into CUDA rebuilds that miss cache.nixos.org and compile from source.
  # Instead, only the packages that actually need the GPU opt in:
  #   - ollama:      via pkgs.ollama-cuda        (modules/apps/ai/ollama.nix)
  #   - llama-cpp:   via pkgs.llama-cpp.override (cudaSupport arg in the import above)
  #   - whisper-gui-cuda: via pkgs.pkgsCuda.python3 (pkgs/default.nix)
  # Do NOT set cudaCapabilities anywhere: pinning to ["8.9"] changes the
  # derivation hash so nothing matches the community cache and everything
  # (magma, torch, ...) compiles from source. Default capabilities resolve
  # to the prebuilt binaries the nix-community CUDA Hydra caches.

  # cache.nixos.org never builds/caches CUDA derivations (unfree license),
  # so these community caches carry prebuilt CUDA packages from the Nixpkgs
  # CUDA team's Hydra jobset.
  nix.settings.extra-substituters = [
    "https://cache.nixos-cuda.org"
    "https://nix-community.cachix.org"
    # Prebuilt CachyOS kernels (nix-cachyos-kernel); only hit with the `pinned` overlay.
    "https://cache.lantian.pub/lantian"
  ];
  nix.settings.extra-trusted-public-keys = [
    "cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M="
    "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
    "lantian:WVGO7vsRMSEN+h7Lp7kv6SAmrkEXgUGbbXm7jMDjBuQ="
  ];

  # CachyOS kernel (custom module) + upstream system optimizations.
  cachyos = {
    enable = true;
    kernel.variant = "latest";
    kernel.lto = true;
    # Ryzen 7 7800X3D uses AMD Zen 4.
    kernel.march = "zen4";
  };
  # cachyos.settings.enable only gates cachyos-settings-nix; each tuning area (zram, sysctl,
  # I/O schedulers, ...) applies only once its own `enable` is set. Swap lives in swap.nix.
  cachyos.settings.enable = true;

  boot.loader.systemd-boot = {
    extraEntries."windows11-atlas.conf" = ''
      title Windows 11 Atlas OS
      efi /EFI/Microsoft/Boot/bootmgfw.efi
      sort-key o_windows_11_atlas
    '';
    # Keep the manual Windows entry ordered after the NixOS-managed boot entries.
    # auto-entries no suppresses automatic detection of other EFI partitions.
    extraInstallCommands = ''
      printf '\nauto-entries no\n' >> /boot/loader/loader.conf
    '';
  };
}
