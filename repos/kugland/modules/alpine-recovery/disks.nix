# The disks of the host, for the image, and the list of those it cannot use.
{
  config,
  lib,
  utils,
}:
let
  cfg = config.boot.alpineRecovery;
  systemdBoot = config.boot.loader.systemd-boot;

  bootMountPoints = [
    config.boot.loader.efi.efiSysMountPoint
  ]
  ++ lib.optional (systemdBoot.xbootldrMountPoint != null) systemdBoot.xbootldrMountPoint;
  isIncluded =
    fs: utils.fsNeededForBoot fs || lib.elem fs.mountPoint (bootMountPoints ++ cfg.extraMountPoints);
  byMountPoint = lib.sort (a: b: a.mountPoint < b.mountPoint) (lib.attrValues config.fileSystems);

  # The links in /dev/disk have spaces as \x20.
  devicePath =
    device:
    let
      tag = builtins.match "(UUID|PARTUUID|LABEL|PARTLABEL)=(.+)" device;
      directory = lib.toLower (lib.head tag);
      name = lib.replaceStrings [ " " ] [ "\\x20" ] (lib.last tag);
    in
    if tag == null then device else "/dev/disk/by-${directory}/${name}";

  # BusyBox's mount would pass these to the kernel, which rejects most of them.
  isForImage =
    option:
    !lib.elem option [
      "auto"
      "group"
      "nofail"
      "nouser"
      "owner"
    ]
    && !lib.hasPrefix "x-" (lib.toLower option);

  disks = {
    luks = lib.mapAttrs (_: volume: devicePath volume.device) config.boot.initrd.luks.devices;
    mounts = map (fs: {
      inherit (fs) mountPoint fsType;
      device = devicePath fs.device;
      options = lib.filter isForImage fs.options;
    }) (lib.filter isIncluded byMountPoint);
    # A random key is lost at shutdown, and the swap with it.
    swap = map (swap: devicePath swap.device) (
      lib.filter (swap: !swap.randomEncryption.enable) config.swapDevices
    );
  };

  # The image has no udev, so it has no links by ID or path, and it does not
  # activate LVM.
  isUsableDevice =
    device:
    builtins.match "/dev/(disk/by-(uuid|partuuid|label|partlabel)/)?[^/]+" device != null
    || lib.any (name: device == "/dev/mapper/${name}") (lib.attrNames disks.luks);
  # Modules are often named like the filesystem they are for.
  isUsableType = type: lib.elem type (cfg.package.fsTypes ++ cfg.extraKernelModules);
  isUsableMount = mount: isUsableType mount.fsType && isUsableDevice mount.device;

  unusableMounts = lib.filter (mount: !isUsableMount mount) disks.mounts;
  unusableSwap = lib.filter (device: !isUsableDevice device) disks.swap;
  unusableLuks = lib.filterAttrs (_: device: !isUsableDevice device) disks.luks;
in
{
  inherit disks;
  unusable =
    map (mount: "${mount.mountPoint} (${mount.device})") unusableMounts
    ++ map (device: "swap (${device})") unusableSwap
    ++ lib.mapAttrsToList (name: device: "LUKS volume ${name} (${device})") unusableLuks;
}
