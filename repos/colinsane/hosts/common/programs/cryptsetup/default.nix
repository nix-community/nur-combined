{ ... }:
{
  sane.programs.cryptsetup = {
    # cryptsetup: typical use is `cryptsetup open /dev/loopxyz mappedName`, and creates `/dev/mapper/mappedName`
    sandbox.extraPaths = [
      "/dev/mapper"
      "/dev/random"
      "/dev/urandom"
      "/run" # it needs the whole directory, at least if using landlock
      # "/proc"
      "/sys/dev/block"
      "/sys/devices"
    ];
    sandbox.capabilities = [ "sys_admin" ];
    sandbox.autodetectCliPaths = "existing";
    sandbox.tryKeepUsers = true;
    sandbox.keepIpc = true;
  };
}
