# What the image has besides its defaults: packages, drivers and firmware.
{
  config,
  lib,
  ...
}:
let
  inherit (lib) mkOption types;
  inherit (config.hardware) cpu;

  mkList =
    description: example:
    mkOption {
      type = types.listOf types.str;
      default = [ ];
      inherit description example;
    };
in
{
  options.boot.alpineRecovery = {
    extraPackages =
      mkList
        ''
          Names of more Alpine packages for the image. They must be on the Extended
          ISO, and their install scripts do not run. Packages that depend on
          Alpine's kernel package do not work. For firmware, use
          {option}`boot.alpineRecovery.extraFirmware`.
        ''
        [
          "tmux"
          "xfsprogs"
        ];
    extraTools = mkOption {
      type = types.listOf types.path;
      default = [ ];
      example = lib.literalExpression ''["''${pkgs.pkgsStatic.hello}/bin/hello"]'';
      description = ''
        Paths of more static programs for the image. Only the programs
        themselves are copied, so they must not need other store paths. They
        go in `/opt/static/bin`, which is last in `PATH`: Alpine's programs of
        the same name, including BusyBox applets, are used instead.
      '';
    };
    extraKernelModules = mkList ''
      Names of more modules from Alpine's `linux-lts` kernel. Their dependencies
      are added automatically, and they are loaded on demand. Filesystems of
      the same name are included in the generated
      {option}`boot.alpineRecovery.fstab`.
    '' [ "amdgpu" ];
    extraFirmware = mkList ''
      Shell patterns of firmware files to include, relative to `lib/firmware` in
      the `linux-firmware` package.
    '' [ "amdgpu/*" ];
    extraInitCommands = mkOption {
      type = types.lines;
      default = "";
      description = ''
        Shell commands to run after the drivers, keymap and font are loaded, just
        before the consoles start. If they fail, the image prints a warning and
        goes on, but a command that hangs blocks the boot.
      '';
    };

    wifi.enable = mkOption {
      type = types.bool;
      default = with config.networking.wireless; enable || iwd.enable;
      defaultText = lib.literalExpression ''
        config.networking.wireless.enable || config.networking.wireless.iwd.enable
      '';
      example = true;
      description = ''
        Whether to include `wifi-up`, which connects to a Wi-Fi network, and the
        drivers for common cards. By default, it is included if this host uses
        `wpa_supplicant` or `iwd`, also through NetworkManager. Most cards also
        need their firmware in {option}`boot.alpineRecovery.extraFirmware`.
      '';
    };

    microcode = {
      intel = mkOption {
        type = types.bool;
        default = cpu.intel.updateMicrocode;
        defaultText = lib.literalExpression "config.hardware.cpu.intel.updateMicrocode";
        description = "Whether to include microcode for Intel processors.";
      };
      amd = mkOption {
        type = types.bool;
        default = cpu.amd.updateMicrocode;
        defaultText = lib.literalExpression "config.hardware.cpu.amd.updateMicrocode";
        description = "Whether to include microcode for AMD processors.";
      };
    };
  };
}
