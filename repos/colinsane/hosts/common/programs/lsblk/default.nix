{ ... }:
{
  sane.programs.lsblk = {
    # N.B.: `lsblk` can discover all block devices, but it cannot discover their mountpoints except by `lsblk --bunpen-path /`
    sandbox.autodetectCliPaths = "existing"; # e.g. `lsblk /dev/sda`
    sandbox.extraPaths = [
      # "/proc/self/mountinfo"
      # "/proc/swaps"
      "/run/udev/data" # `lsblk --fs`: needed to populate FSTYPE, LABEL, UUID, ...
      "/sys/block"
      "/sys/class"
      "/sys/dev/block"
      "/sys/devices"
    ];
  };
}
