# Generates the tables for nixos-unlock, nixos-mount and discard-hibernation
# from a NixOS configuration, leaving out what the image cannot use.
{ lib }:
let
  # The scripts in the image split lines at spaces and know no escapes.
  isPlain = text: builtins.match "[^[:space:]\\]+" text != null;

  mountOptions =
    fs:
    let
      options = lib.filter (o: o != "nofail" && !lib.hasPrefix "x-" o) fs.options;
    in
    if options == [ ] then "defaults" else lib.concatStringsSep "," options;
in
rec {
  # Types that the kernel modules in every image can mount.
  fsTypes = [
    "auto"
    "btrfs"
    "exfat"
    "ext2"
    "ext3"
    "ext4"
    "f2fs"
    "ntfs"
    "vfat"
    "xfs"
  ];

  # The path of a device as the image knows it, or null if it does not. There
  # is no udev, so there are no links by ID or path, and LVM is not activated.
  normalizeDevice =
    device:
    let
      tag = builtins.match "(UUID|PARTUUID|LABEL|PARTLABEL)=([^/]+)" device;
      path = if tag == null then device else "/dev/disk/by-${lib.toLower (lib.head tag)}/${lib.last tag}";
      known = builtins.match "/dev/(disk/by-(uuid|partuuid|label|partlabel)/|mapper/)?[^/]+" path;
    in
    if device != null && known != null && isPlain path then path else null;

  # Whether a device is meant to be a disk, unlike tmpfs or a bind mount.
  isDisk =
    device:
    device != null
    && (lib.hasPrefix "/dev/" device || builtins.match "(PART)?(UUID|LABEL)=.*" device != null);

  # Why the image cannot use a device, or null if nothing speaks against it:
  # a reason, and whether the disk can still be mounted by hand. volumes are the
  # names of the LUKS volumes it unlocks, or null if unknown. A volume group or
  # RAID that is named by UUID goes unnoticed.
  deviceProblem =
    volumes: device:
    let
      mapped = builtins.match "/dev/mapper/(.*)" device;
      other = builtins.match "/dev/([^/]+)/.*" device;
    in
    if !isDisk device then
      {
        reason = "it is not on a disk that the image can find";
        byHand = false;
      }
    else if !isPlain device then
      {
        reason = "the scripts in the image cannot handle spaces and backslashes";
        byHand = true;
      }
    else if lib.hasPrefix "/dev/md" device then
      {
        reason = "it seems to be on RAID, which the image does not support";
        byHand = false;
      }
    else if lib.hasPrefix "/dev/zvol/" device then
      {
        reason = "the image has no ZFS support";
        byHand = false;
      }
    else if
      (mapped != null && volumes != null && !lib.elem (lib.head mapped) volumes)
      || (
        other != null
        && !lib.elem (lib.head other) [
          "disk"
          "mapper"
        ]
      )
    then
      {
        reason = "it seems to be on LVM, which only works by hand, after vgchange -ay";
        byHand = true;
      }
    else if normalizeDevice device == null then
      {
        reason = "the image only finds disks by-uuid, by-partuuid, by-label or by-partlabel";
        byHand = true;
      }
    else
      null;

  # The same for a filesystem. extraTypes are more types that this image
  # supports.
  mountProblem =
    {
      volumes ? null,
      extraTypes ? [ ],
    }:
    fs:
    if fs.fsType == "zfs" then
      {
        reason = "the image has no ZFS support";
        byHand = false;
      }
    else if isDisk fs.device && !lib.elem fs.fsType (fsTypes ++ extraTypes) then
      {
        reason = "the image has no driver for ${fs.fsType}";
        byHand = false;
      }
    else if
      !isDisk fs.device
      && lib.elem fs.fsType [
        "overlay"
        "ramfs"
        "tmpfs"
      ]
    # In RAM, so there is nothing to mount. The disks have the rest.
    then
      deviceProblem volumes fs.device // { byHand = true; }
    else if isDisk fs.device && !isPlain fs.mountPoint then
      {
        reason = "the scripts in the image cannot handle spaces and backslashes";
        byHand = true;
      }
    else
      deviceProblem volumes fs.device;

  # Whether a filesystem belongs in the fstab.
  usable =
    extraTypes: fs:
    lib.elem fs.fsType (fsTypes ++ extraTypes)
    && normalizeDevice fs.device != null
    && isPlain fs.mountPoint;

  mkFstab =
    {
      fileSystems,
      swapDevices,
      extraTypes ? [ ],
    }:
    lib.concatLines (
      map (fs: "${normalizeDevice fs.device} ${fs.mountPoint} ${fs.fsType} ${mountOptions fs} 0 0") (
        lib.filter (usable extraTypes) fileSystems
      )
      ++ map (swap: "${normalizeDevice swap.device} none swap defaults 0 0") (
        lib.filter (s: !s.randomEncryption.enable && normalizeDevice s.device != null) swapDevices
      )
    );

  # Takes boot.initrd.luks.devices.
  mkCrypttab =
    devices:
    lib.concatLines (
      lib.mapAttrsToList (name: luks: "${name} ${normalizeDevice luks.device} none luks") (
        lib.filterAttrs (_: luks: normalizeDevice luks.device != null) devices
      )
    );
}
