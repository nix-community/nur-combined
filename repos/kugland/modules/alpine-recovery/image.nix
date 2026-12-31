# The image for this host, with its boot entry and general settings.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib) mkOption types;
  cfg = config.boot.alpineRecovery;
  inherit (config.hardware) cpu;

  image = cfg.package.override {
    inherit (cfg)
      consoles
      crypttab
      extraFirmware
      extraInitCommands
      extraKernelModules
      extraPackages
      font
      fstab
      helpText
      hostName
      kernelParams
      keymap
      mirror
      sortKey
      title
      xkb
      ;
    wifi = cfg.wifi.enable;
    # Copies paths to the store, which toString would not.
    extraTools = map (tool: "${tool}") cfg.extraTools;
    consolePackages = config.console.packages;
    microcode =
      lib.optional cfg.microcode.intel "${cpu.intel.microcodePackage}/intel-ucode.img"
      ++ lib.optional cfg.microcode.amd "${cpu.amd.microcodePackage}/amd-ucode.img";
  };
in
{
  options.boot.alpineRecovery = {
    package = mkOption {
      type = types.package;
      # Not from an overlay, so that the module works on its own.
      default = pkgs.callPackage ../../pkgs/alpine-recovery { };
      defaultText = lib.literalMD "`alpine-recovery` from this repository, built with the host's `pkgs`";
      description = ''
        The image to customize. It must accept the arguments of the default
        package through `override`.
      '';
    };
    image = mkOption {
      type = types.package;
      readOnly = true;
      default = image;
      defaultText = lib.literalMD "{option}`boot.alpineRecovery.package` with this host's settings";
      description = "The image for this host, before it is signed.";
    };

    kernelParams = mkOption {
      type = types.listOf types.str;
      # Without nodefer, the framebuffer console only starts at the first
      # output, and init would set the font too early.
      default = [
        "quiet"
        "fbcon=nodefer"
      ];
      description = ''
        Kernel parameters. Without `fbcon=nodefer`, the font may be reset during
        the boot.
      '';
    };
    title = mkOption {
      type = types.singleLineStr;
      default = "Alpine Recovery";
      description = "Name in the boot menu. The Alpine version is added to it.";
    };
    sortKey = mkOption {
      type = types.strMatching "[a-z0-9._-]+";
      default = "zz-alpine-recovery";
      description = ''
        Key that systemd-boot sorts the entry by. The default puts it after the
        NixOS generations.
      '';
    };
    hostName = mkOption {
      type = types.singleLineStr;
      default = "recovery";
      description = "Host name of the running image.";
    };
    mirror = mkOption {
      type = types.singleLineStr;
      default = "https://dl-cdn.alpinelinux.org/alpine";
      description = ''
        Mirror that `apk` uses in the running image. The packages in the image
        itself come from the ISO.
      '';
    };
    keepPackages = mkOption {
      type = types.bool;
      default = true;
      description = ''
        Whether to protect the Alpine packages, about 260 MB, from the garbage
        collector. Without them, a nixpkgs update needs the 1.5 GB ISO to rebuild
        the image, and fails if it cannot be downloaded.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    system.extraDependencies = lib.mkIf cfg.keepPackages [ image.apks ];
  };
}
