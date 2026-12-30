# The disks that the image unlocks and mounts, and warnings about those that it
# cannot.
{
  config,
  lib,
  options,
  utils,
  ...
}:
let
  inherit (lib) mkOption types;
  cfg = config.boot.alpineRecovery;
  opts = options.boot.alpineRecovery;
  systemdBoot = config.boot.loader.systemd-boot;
  esp = config.boot.loader.efi.efiSysMountPoint;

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
in
{
  options.boot.alpineRecovery = {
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
  };

  config = lib.mkIf cfg.enable {
    warnings = map (text: "boot.alpineRecovery: ${text}") (
      lib.optionals (isGenerated opts.fstab) (mountWarnings ++ swapWarnings ++ mountPointWarnings)
      ++ lib.optionals (isGenerated opts.crypttab) luksWarnings
    );
  };
}
