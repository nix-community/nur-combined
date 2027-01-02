# Keeps an Alpine recovery image on the ESP, next to the generations that
# lanzaboote or systemd-boot installs.
{
  config,
  lib,
  pkgs,
  utils,
  ...
}:
let
  inherit (lib) mkOption types;
  inherit (config.hardware) cpu;
  cfg = config.boot.alpineRecovery;

  inherit (import ./disks.nix { inherit config lib utils; }) disks unusable;
  mountPoints = lib.catAttrs "mountPoint" (lib.attrValues config.fileSystems);
  unknownMountPoints = lib.subtractLists mountPoints cfg.extraMountPoints;

  hasLanzaboote = config.boot.lanzaboote.enable or false;
  hasSystemdBoot = config.boot.loader.systemd-boot.enable;

  image = cfg.package.override {
    inherit (cfg)
      extraFirmware
      extraKernelModules
      extraPackages
      font
      keymap
      xkbLayout
      ;
    inherit disks;
    consolePackages = config.console.packages;
    microcode =
      lib.optional cpu.intel.updateMicrocode "${cpu.intel.microcodePackage}/intel-ucode.img"
      ++ lib.optional cpu.amd.updateMicrocode "${cpu.amd.microcodePackage}/amd-ucode.img";
  };

  mkNames =
    example: description:
    mkOption {
      type = types.listOf types.str;
      default = [ ];
      inherit example description;
    };

  mkKeyboard =
    default: description:
    mkOption {
      type = types.str;
      inherit default description;
      defaultText = lib.literalMD "that of {option}`boot.alpineRecovery.package`, `\"us\"`";
      example = "br";
    };
in
{
  imports = [ ./boot-loader.nix ];

  options.boot.alpineRecovery = {
    enable = mkOption {
      type = types.bool;
      default = false;
      example = true;
      description = ''
        Whether to keep an Alpine recovery image on the EFI system partition.
        It is listed in the boot menu, runs from RAM and can unlock, mount and
        enter this host's NixOS.

        The image gives a root shell to anyone at the keyboard.
      '';
    };

    package = mkOption {
      type = types.package;
      # Not from an overlay, so that the module works on its own.
      default = pkgs.callPackage ../../pkgs/alpine-recovery { };
      defaultText = lib.literalMD "`alpine-recovery` from this repository, built with the host's `pkgs`";
      description = ''
        The image to customize. Settings without an option, such as `consoles`
        and `kernelParams`, can be changed with its `override`.
      '';
    };

    image = mkOption {
      type = types.package;
      readOnly = true;
      default = image;
      defaultText = lib.literalMD "{option}`boot.alpineRecovery.package` with this host's settings";
      description = "The image for this host, before it is signed.";
    };

    extraPackages = mkNames [ "tmux" "xfsprogs" ] ''
      Names of more Alpine packages for the image. They must be on the Extended
      ISO, and their install scripts do not run. Packages that need Alpine's
      kernel package or its `linux-firmware` packages do not work. For
      firmware, use {option}`boot.alpineRecovery.extraFirmware`.
    '';

    extraKernelModules = mkNames [ "amdgpu" ] ''
      Names of more modules from Alpine's `linux-lts` kernel. Their dependencies
      are added automatically, and they are loaded on demand. `nixos-mount` also
      mounts filesystems of the same name. `amdgpu` does not start without its
      firmware in {option}`boot.alpineRecovery.extraFirmware`.
    '';

    extraFirmware = mkNames [ "amdgpu/*" ] ''
      Shell patterns of firmware files to include, relative to `lib/firmware` in
      the `linux-firmware` package. They cannot start with `/` or contain `..`,
      and each has to match something. Most Wi-Fi cards need firmware.
    '';

    extraMountPoints = mkOption {
      type = types.listOf types.str;
      default = lib.intersectLists [ "/home" ] mountPoints;
      defaultText = lib.literalMD "`[ \"/home\" ]` if the host has it, else `[ ]`";
      description = ''
        Mount points that `nixos-mount` mounts, besides the ones needed for boot
        and the boot partitions. They must be in {option}`fileSystems`.
      '';
    };

    keymap = mkKeyboard cfg.package.keymap ''
      Keymap of the consoles: the name of a file in Alpine's `kbd-bkeymaps`
      package, without `.bmap.gz`. These are not the names that
      {option}`console.keyMap` takes.
    '';

    xkbLayout = mkKeyboard cfg.package.xkbLayout ''
      Keyboard layout in X, for `gparted-up`. It must be one of those listed
      in {manpage}`xkeyboard-config(7)`, which Alpine has too. The build does
      not check it.
    '';

    font = mkOption {
      type = types.nullOr (types.either types.str types.path);
      default = config.console.font;
      defaultText = lib.literalExpression "config.console.font";
      description = ''
        Font of the consoles, as in {option}`console.font`. It must be a PSF
        font. With `null`, the kernel's own font is used.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = pkgs.stdenv.hostPlatform.isx86_64;
        message = "boot.alpineRecovery only supports x86_64.";
      }
      {
        assertion = hasLanzaboote || hasSystemdBoot;
        message = "boot.alpineRecovery needs boot.lanzaboote or boot.loader.systemd-boot.";
      }
      {
        assertion = unknownMountPoints == [ ];
        message = "boot.alpineRecovery.extraMountPoints has names that are not in fileSystems: ${lib.concatStringsSep ", " unknownMountPoints}";
      }
    ];

    warnings = lib.optional (unusable != [ ]) (
      "boot.alpineRecovery: the image cannot use these, see the README: "
      + lib.concatStringsSep ", " unusable
    );

    # Without them, the next nixpkgs update downloads them again, or fails if it
    # cannot.
    system.extraDependencies = [ image.apks ];
  };
}
