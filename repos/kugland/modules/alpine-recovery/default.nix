# Keeps an Alpine recovery image on the ESP, next to the generations that
# lanzaboote or systemd-boot installs.
{
  config,
  lib,
  options,
  pkgs,
  utils,
  ...
}:
let
  inherit (lib) mkOption types;
  cfg = config.boot.alpineRecovery;
  opts = options.boot.alpineRecovery;
  # Its module may not be imported at all.
  lanzaboote = config.boot.lanzaboote or { enable = false; };
  systemdBoot = config.boot.loader.systemd-boot;
  esp = config.boot.loader.efi.efiSysMountPoint;
  inherit (config.hardware) cpu;

  install = pkgs.callPackage ../../pkgs/alpine-recovery/install.nix { };
  disks = import ../../pkgs/alpine-recovery/disks.nix { inherit lib; };

  # What nixos-unlock, nixos-mount and discard-hibernation need to know, from
  # this host's own configuration.
  bootMountPoints = [
    esp
  ]
  ++ lib.optional (systemdBoot.xbootldrMountPoint != null) systemdBoot.xbootldrMountPoint;
  mounts = lib.filter (
    fs: utils.fsNeededForBoot fs || lib.elem fs.mountPoint (bootMountPoints ++ cfg.extraMountPoints)
  ) (lib.sort (a: b: a.mountPoint < b.mountPoint) (lib.attrValues config.fileSystems));
  luksDevices = config.boot.initrd.luks.devices;
  # Modules are often named like the filesystem they are for.
  extraTypes = cfg.extraKernelModules;

  # Better to learn now than during a recovery what the image cannot do. There
  # is nothing to say about tables written by hand.
  isGenerated = option: option.highestPrio == (lib.mkOptionDefault null).priority;
  volumes = if isGenerated opts.crypttab then lib.attrNames luksDevices else null;
  describe = fs: "${fs.mountPoint} (${fs.fsType} from ${toString fs.device})";
  mountProblems =
    lib.filter
      (
        {
          fs,
          problem,
        }:
        problem != null && (isNeeded fs || fs.fsType == "zfs" || disks.isDisk fs.device)
      )
      (
        map (fs: {
          inherit fs;
          problem = disks.mountProblem { inherit volumes extraTypes; } fs;
        }) mounts
      );
  isNeeded =
    fs:
    lib.elem fs.mountPoint [
      "/"
      "/nix"
      "/nix/store"
    ];
  # Mounting by hand only helps if it works for the whole system.
  byHand = lib.all (
    {
      fs,
      problem,
    }:
    problem.byHand || !isNeeded fs
  ) mountProblems;
  mountWarnings = map (
    {
      fs,
      problem,
    }:
    if fs.mountPoint == "/" then
      "nixos-mount will not work on this host, because the image cannot mount ${describe fs}: ${problem.reason}. "
      + (
        if byHand then
          "Mount the disks by hand and use nixos-chroot."
        else
          "As it is, you cannot mount the system by hand either."
      )
    else
      "nixos-mount will not mount ${describe fs}: ${problem.reason}."
  ) mountProblems;
  swapWarnings = lib.concatMap (
    swap:
    let
      problem = disks.deviceProblem volumes swap.device;
    in
    lib.optional (
      problem != null && disks.isDisk swap.device && !swap.randomEncryption.enable
    ) "discard-hibernation will not find the swap ${swap.device}: ${problem.reason}."
  ) config.swapDevices;
  luksWarnings = lib.concatLists (
    lib.mapAttrsToList (
      name: luks:
      let
        problem = disks.deviceProblem volumes luks.device;
      in
      lib.optional (
        problem != null
      ) "nixos-unlock will not unlock ${name} (${luks.device}): ${problem.reason}."
    ) luksDevices
  );
  # The default does not have to exist, but what the user names does.
  mountPointWarnings = lib.optionals (!isGenerated opts.extraMountPoints) (
    map (dir: "extraMountPoints has ${dir}, which is not in fileSystems.") (
      lib.subtractLists (map (fs: fs.mountPoint) mounts) cfg.extraMountPoints
    )
  );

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
      ;
    wifi = cfg.wifi.enable;
    # Copies paths to the store, which toString would not.
    extraTools = map (tool: "${tool}") cfg.extraTools;
    consolePackages = config.console.packages;
    microcode =
      lib.optional cfg.microcode.intel "${cpu.intel.microcodePackage}/intel-ucode.img"
      ++ lib.optional cfg.microcode.amd "${cpu.amd.microcodePackage}/amd-ucode.img";
  };

  installArgs = {
    image = "${image}/alpine-recovery.efi";
    inherit esp;
  }
  // lib.optionalAttrs cfg.signing.enable {
    # Not interpolated, so that Nix does not copy the key to the store.
    key = toString cfg.signing.keyFile;
    # The certificate is public, and a path in a flake needs the copy.
    cert = lib.optionalString (cfg.signing.certFile != null) "${cfg.signing.certFile}";
  };

  mkList =
    description: example:
    mkOption {
      type = types.listOf types.str;
      default = [ ];
      inherit description example;
    };
in
{
  options.boot = {
    alpineRecovery = {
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

      keymap = mkOption {
        type = types.either types.str types.path;
        default = config.console.keyMap;
        defaultText = lib.literalExpression "config.console.keyMap";
        description = "Keymap of the consoles, as in {option}`console.keyMap`.";
      };
      font = mkOption {
        type = types.nullOr (types.either types.str types.path);
        default = config.console.font;
        defaultText = lib.literalExpression "config.console.font";
        description = ''
          Font of the consoles, as in {option}`console.font`. It must be a PSF
          font. With `null`, the kernel's own font is used.
        '';
      };
      consoles = mkOption {
        type = types.nonEmptyListOf types.str;
        default = [
          "tty1"
          "tty2"
          "tty3"
        ];
        example = [
          "tty1"
          "ttyS0"
        ];
        description = "Terminals to start a shell on.";
      };
      helpText = mkOption {
        type = types.lines;
        default = import ../../pkgs/alpine-recovery/help.nix {
          inherit lib;
          wifi = cfg.wifi.enable;
        };
        defaultText = lib.literalMD "a summary of the commands in the image";
        example = lib.literalExpression ''
          options.boot.alpineRecovery.helpText.default + "\n  Backups are on the NAS.\n"
        '';
        description = ''
          Text to show when a shell starts on a console. Setting this replaces the
          default. To add to it instead, start from the default, as in the example.
        '';
      };

      crypttab = mkOption {
        type = types.lines;
        default = disks.mkCrypttab luksDevices;
        defaultText = lib.literalMD "generated from {option}`boot.initrd.luks.devices`";
        description = ''
          LUKS volumes that `nixos-unlock` unlocks, in crypttab format. Setting this
          replaces the generated text.
        '';
      };
      fstab = mkOption {
        type = types.lines;
        default = disks.mkFstab {
          fileSystems = mounts;
          inherit (config) swapDevices;
          inherit extraTypes;
        };
        defaultText = lib.literalMD "generated from {option}`fileSystems` and {option}`swapDevices`";
        description = ''
          Filesystems that `nixos-mount` mounts, and swap for `discard-hibernation`,
          in fstab format. The generated text has the filesystems needed for boot,
          the boot partitions and
          {option}`boot.alpineRecovery.extraMountPoints`, except those that the
          image cannot mount. Setting this replaces it.

          `nixos-mount` supports neither LVM nor RAID. A warning says so if a device
          is recognizable as such, but not if it is given by UUID.
        '';
      };
      extraMountPoints = mkOption {
        type = types.listOf types.str;
        default = [ "/home" ];
        description = ''
          Mount points to include in the generated
          {option}`boot.alpineRecovery.fstab`, besides the ones needed for boot and
          the boot partitions.
        '';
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

      signing = {
        enable = mkOption {
          type = types.bool;
          default = lanzaboote.enable;
          defaultText = lib.literalMD "whether lanzaboote is enabled";
          description = "Whether to sign the image for Secure Boot.";
        };
        keyFile = mkOption {
          type = types.nullOr types.externalPath;
          default = if lanzaboote.enable then toString lanzaboote.privateKeyFile else null;
          defaultText = lib.literalMD "lanzaboote's private key, if it is enabled";
          description = "Private key to sign with. It must not be in the Nix store.";
        };
        certFile = mkOption {
          type = types.nullOr types.path;
          default = if lanzaboote.enable then toString lanzaboote.publicKeyFile else null;
          defaultText = lib.literalMD "lanzaboote's certificate, if it is enabled";
          description = "Certificate of the private key.";
        };
      };
    };

    # Wrapping the hook with a definition based on its own value would recurse
    # forever, so extend the option instead.
    loader.external.installHook = mkOption {
      apply =
        hook:
        if cfg.enable && lanzaboote.enable then
          install.mkHook (installArgs // { lzbtHook = hook; })
        else
          hook;
    };
  };

  config = lib.mkIf cfg.enable {
    boot.loader.systemd-boot.extraInstallCommands = lib.mkIf (
      systemdBoot.enable && !lanzaboote.enable
    ) (lib.mkAfter (install.mkInstallCommand installArgs));

    system.extraDependencies = lib.mkIf cfg.keepPackages [ image.apks ];

    warnings = map (text: "boot.alpineRecovery: ${text}") (
      lib.optionals (isGenerated opts.fstab) (mountWarnings ++ swapWarnings ++ mountPointWarnings)
      ++ lib.optionals (isGenerated opts.crypttab) luksWarnings
    );

    assertions = [
      {
        assertion = pkgs.stdenv.hostPlatform.isx86_64;
        message = "boot.alpineRecovery only supports x86_64.";
      }
      {
        assertion = lanzaboote.enable || systemdBoot.enable;
        message = "boot.alpineRecovery needs boot.lanzaboote or boot.loader.systemd-boot.";
      }
      {
        assertion = cfg.signing.enable -> cfg.signing.keyFile != null && cfg.signing.certFile != null;
        message = "boot.alpineRecovery.signing needs both keyFile and certFile.";
      }
    ];
  };
}
