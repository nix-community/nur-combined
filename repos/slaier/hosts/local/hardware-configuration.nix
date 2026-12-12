{
  config,
  lib,
  modulesPath,
  pkgs,
  ...
}:
{
  imports = [
    (modulesPath + "/installer/scan/not-detected.nix")
    ./filesystem.nix
  ];

  boot.tmp.cleanOnBoot = true;
  boot.initrd.availableKernelModules = [
    "nvme"
    "xhci_pci"
    "ahci"
    "usbhid"
    "usb_storage"
    "sd_mod"
  ];
  boot.initrd.kernelModules = [ ];
  boot.kernelModules = [
    "it87"
    "kvm-amd"
  ];
  # The in-tree it87 driver ships it87.ko.xz in kernel/drivers/hwmon/, which
  # conflicts with the out-of-tree it87 module during aggregateModules
  # (buildEnv) merging. Move the out-of-tree it87 files into updates/ to avoid
  # the path clash, keeping the out-of-tree it87 that supports this host's
  # IT8686E Super I/O chip.
  boot.extraModulePackages = [
    (config.boot.kernelPackages.it87.overrideAttrs (old: {
      postInstall = (old.postInstall or "") + ''
        for moddir in "$out"/lib/modules/*; do
          if [ -d "$moddir/kernel/drivers/hwmon" ]; then
            mkdir -p "$moddir/updates"
            mv "$moddir/kernel/drivers/hwmon"/* "$moddir/updates/"
            rmdir -p "$moddir/kernel/drivers/hwmon" 2>/dev/null || true
          fi
        done
      '';
    }))
  ];
  boot.extraModprobeConfig = ''
    options it87 ignore_resource_conflict=1
  '';
  boot.kernelParams = [
    "amdgpu.ppfeaturemask=0xffffffff"
    "amdgpu.gpu_recovery=1"
    "amdgpu.send_sigterm=1"
    "zswap.enabled=1"
  ];

  services.fstrim.enable = true;

  # Enables DHCP on each ethernet and wireless interface. In case of scripted networking
  # (the default) this is the recommended approach. When using systemd-networkd it's
  # still possible to use this option, but it's recommended to use it in conjunction
  # with explicit per-interface declarations with `networking.interfaces.<interface>.useDHCP`.
  networking.useDHCP = false;
  networking.interfaces.enp5s0.useDHCP = lib.mkDefault true;

  hardware.cpu.amd.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;

  hardware.logitech.wireless = {
    enable = true;
  };
  programs.solaar.enable = true;

  hardware.graphics = {
    enable = true;
    enable32Bit = true;
    extraPackages = with pkgs; [
      mesa.opencl
    ];
  };

  environment.variables = {
    RUSTICL_ENABLE = "radeonsi";
  };

  environment.systemPackages = with pkgs; [
    amdgpu_top
    clinfo
  ];

  hardware.fancontrol =
    let
      gpu = "/sys/devices/pci0000:00/0000:00:03.1/0000:07:00.0/hwmon/hwmon[[:print:]]*";
    in
    {
      enable = true;
      config = ''
        INTERVAL=4
        FCTEMPS=${gpu}/pwm1=${gpu}/temp1_input
        FCFANS=${gpu}/pwm1=${gpu}/fan1_input
        MINTEMP=${gpu}/pwm1=55
        MAXTEMP=${gpu}/pwm1=70
        MINSTART=${gpu}/pwm1=75
        MINSTOP=${gpu}/pwm1=0
        MAXPWM=${gpu}/pwm1=170
      '';
    };

  services.udev.extraRules = ''
    ${lib.strings.concatStringsSep ", " [
      ''ACTION=="add"''
      ''SUBSYSTEM=="hwmon"''
      ''ATTR{name}=="amdgpu"''
      ''ATTRS{power_dpm_force_performance_level}=="auto"''
      ''ATTR{power1_cap}="172000000"''
      ''RUN+="${pkgs.writeShellScript "sysfs-reload" ''
        set -o errexit
        cd $1
        [[ -e power_dpm_force_performance_level ]]
        [[ -e pp_od_clk_voltage ]]
        echo "manual" > power_dpm_force_performance_level
        echo "s 0 300 750" > pp_od_clk_voltage
        echo "s 1 845 750" > pp_od_clk_voltage
        echo "s 2 1055 800" > pp_od_clk_voltage
        echo "s 3 1175 900" > pp_od_clk_voltage
        echo "s 4 1270 900" > pp_od_clk_voltage
        echo "s 5 1330 900" > pp_od_clk_voltage
        echo "s 6 1385 950" > pp_od_clk_voltage
        echo "s 7 1450 1000" > pp_od_clk_voltage
        echo "c" > pp_od_clk_voltage
        echo "m" > pp_od_clk_voltage
        echo "m 2 2250 950" > pp_od_clk_voltage
        echo "c" > pp_od_clk_voltage
        echo "auto" > power_dpm_force_performance_level
      ''} %S%p/device"''
    ]}
    # 3554:fa09 - wireless keyboard receiver, disable autosuspend to avoid drops
    ACTION=="add", SUBSYSTEM=="usb", ATTR{idVendor}=="3554", ATTR{idProduct}=="fa09", ATTR{power/autosuspend_delay_ms}="-1"
    SUBSYSTEM=="tty", ATTRS{idVendor}=="1a86", ATTRS{idProduct}=="55d3", SYMLINK+="tty_nano_esp32c6", MODE="0666"
    SUBSYSTEM=="tty", ATTRS{idVendor}=="303a", ATTRS{idProduct}=="1001", SYMLINK+="tty_xiao_esp32c6", MODE="0666"
  '';

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
}
