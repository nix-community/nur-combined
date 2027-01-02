{
  inputs,
  lib,
  pkgs,
  modulesPath,
  ...
}:

{
  imports = [
    inputs.nixos-hardware.nixosModules.common-cpu-intel
    inputs.nixos-hardware.nixosModules.common-gpu-nvidia
    inputs.nixos-hardware.nixosModules.common-pc-ssd
    (modulesPath + "/installer/scan/not-detected.nix")
  ];

  boot = {
    initrd = {
      availableKernelModules = [
        "xhci_pci"
        "ahci"
        "usbhid"
        "uas"
        "usb_storage"
        "sd_mod"
        "sr_mod"
        "rtsx_usb_sdmmc"
      ];
      kernelModules = [ ];
    };

    # Disable UAS for the Samsung T7 Shield after repeated USB resets.
    kernelParams = [ "usb-storage.quirks=04e8:61fb:u" ];
    kernelModules = [ "kvm-intel" ];
    extraModulePackages = [ ];
  };

  fileSystems = {
    "/" = {
      device = "/dev/disk/by-uuid/986f70f2-b346-426c-acda-2535ed47e678";
      fsType = "btrfs";
      options = [
        "subvol=root"
        "compress=zstd"
      ];
    };

    "/home" = {
      device = "/dev/disk/by-uuid/986f70f2-b346-426c-acda-2535ed47e678";
      fsType = "btrfs";
      options = [
        "subvol=home"
        "compress=zstd"
      ];
    };

    "/nix" = {
      device = "/dev/disk/by-uuid/986f70f2-b346-426c-acda-2535ed47e678";
      fsType = "btrfs";
      options = [
        "subvol=nix"
        "compress=zstd"
        "noatime"
      ];
    };

    "/boot" = {
      device = "/dev/disk/by-uuid/9991-6C57";
      fsType = "vfat";
      options = [
        "fmask=0077"
        "dmask=0077"
      ];
    };
  };

  swapDevices = lib.mkForce [ ];

  # Enables DHCP on each ethernet and wireless interface. In case of scripted networking
  # (the default) this is the recommended approach. When using systemd-networkd it's
  # still possible to use this option, but it's recommended to use it in conjunction
  # with explicit per-interface declarations with `networking.interfaces.<interface>.useDHCP`.
  networking.useDHCP = lib.mkDefault true;
  # networking.interfaces.enp3s0.useDHCP = lib.mkDefault true;
  # networking.interfaces.wlo1.useDHCP = lib.mkDefault true;

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";

  # To isolate the open kernel module and mandatory GSP firmware path:
  # boot.kernelPackages = lib.mkForce (pkgs.linuxPackagesFor fixedKernel);
  # boot.extraModprobeConfig = lib.mkAfter ''
  #   options nvidia NVreg_EnableGpuFirmware=0
  # '';
  # hardware.nvidia.open = lib.mkForce false;

  hardware = {
    graphics = {
      enable = true;
      extraPackages = with pkgs; [
        libva-vdpau-driver
        libvdpau-va-gl

        nvidia-vaapi-driver
      ];
    };

    nvidia = {
      open = true;

      powerManagement.enable = true;
      ## Fine-grained power management. Turns off GPU when not in use.
      ## Experimental and only works on modern Nvidia GPUs (Turing or newer).
      powerManagement.finegrained = false;

      ## videoDrivers [ "nvidia" ] handle by nixos-hardware
      ## modesetting enabled by default
      ## prime and offset enabled by nixos-hardware

      prime = {
        nvidiaBusId = "PCI:2:0:0";
        intelBusId = "PCI:0:2:0";
      };
    };

    logitech.wireless.enable = true; # ltunify
  };
}
