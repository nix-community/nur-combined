{
  lib,
  inputs,
  pkgs,
  vaculib,
  vacuModules,
  vacuRoot,
  ...
}:
{
  imports = [
    inputs.nixos-hardware.nixosModules.framework-16-7040-amd
    vacuModules.sops
    /${vacuRoot}/tf2
    {
      # vacu.packages.wireshark.enable = lib.mkForce false;
      programs.wireshark.enable = true;
      vacu.packages.kicad.package = pkgs.kicad.override {
        addons = with pkgs.kicadAddons; [
          # kikit # requires insecure package
          # kikit-library
        ];
        withJava = true;
      };
    }
  ]
  ++ vaculib.directoryGrabberList ./.;

  vacu.hostName = "fw";
  vacu.shell.color = "magenta";
  vacu.verifySystem.expectedMac = "e8:65:38:52:5c:59";
  vacu.systemKind = "laptop";

  boot.binfmt.emulatedSystems = [ "aarch64-linux" ];
  # standard kernel: waydroid works, always zfs-compatible
  # lqx kernel: games run with less stutters
  # boot.kernelPackages = pkgs.linuxKernel.packages.linux_lqx;
  boot.kernelPackages = pkgs.linuxKernel.packages.linux_6_18;

  networking.networkmanager.enable = true;
  services.irqbalance.enable = true;
  # boot.kernelParams = [ "nvme.noacpi=1" ]; # DONT DO IT: breaks shit even more

  services.fprintd.enable = false; # kinda broken

  users.users.shelvacu.extraGroups = [ "dialout" ];

  systemd.tmpfiles.settings."10-javi-wallpapers" = {
    "/home/shelvacu/javi-wallpapers"."L".argument = "${inputs.javi-wallpapers}/desktop";
  };

  programs.steam = {
    enable = true;
    extraCompatPackages = [ pkgs.proton-ge-bin ];
    protontricks.enable = true;
    remotePlay.openFirewall = true;
  };

  vacu.packages = ''
    _2ship2harkinian
    android-studio
    darktable
    framework-tool
    fw-ectool
    headsetcontrol
    intiface-central
    # osu-lazer # build broken
    mumble
    mullvad-vpn
    obs-studio
    jellyfin-media-player # depends on marked-insecure qtwebengine :weary:
    kdePackages.ktorrent
    linphone
    exfat
    exfatprogs
    gparted
    freecad

    prusa-slicer
    uvtools
    kicad
    wireguard-tools
    keyspersecond
    saturn4-bridge
  '';

  # add as a local configuration source in PrusaSlicer's wizard
  environment.etc."PrusaSlicer/uvtools-sla.zip".source =
    "${pkgs.prusa-slicer-uvtools-profiles}/share/PrusaSlicer/uvtools-sla.zip";

  services.power-profiles-daemon.enable = true;

  networking.firewall.enable = false;

  services.xserver.enable = true;
  services.displayManager.sddm.enable = true;
  services.desktopManager.plasma6.enable = true;
  programs.system-config-printer.enable = true;

  networking.hostId = "c6e309d5";

  services.openssh.enable = true;
  system.stateVersion = "23.11"; # Did you read the comment?
  boot.initrd.availableKernelModules = [
    "nvme"
    "xhci_pci"
    "thunderbolt"
    "usb_storage"
    "usbhid"
    "sd_mod"
  ];
  boot.kernelModules = [ "kvm-amd" ];

  boot.zfs.forceImportRoot = false;

  fileSystems."/" = {
    device = "fw/root";
    fsType = "zfs";
  };

  fileSystems."/cache" = {
    device = "fw/cache";
    fsType = "zfs";
  };

  fileSystems."/home/shelvacu/cache" = {
    device = "/cache/shelvacu";
    fsType = "none";
    options = [
      "bind"
      "nofail"
    ];
  };

  hardware.cpu.amd.updateMicrocode = true;
  hardware.enableAllFirmware = true;
  hardware.graphics = {
    enable = true;
    enable32Bit = true;
    extraPackages = [ pkgs.rocmPackages.clr.icd ];
  };
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
    disabledPlugins = [ "spp" ];
    settings.General.Experimental = true;
  };
  hardware.openrazer = {
    enable = true;
    users = [ "shelvacu" ];
  };
  services.blueman.enable = true;
  programs.nix-ld.enable = true;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };

  services.postgresql.enable = true; # for development

  vacu.programs.thunderbird.enable = true;
}
