{ ... }:
{
  sane.programs.dmesg = {
    sandbox.extraPaths = [
      "/dev/kmsg"
    ];
    sandbox.capabilities = [
      "syslog" # to read the kernel log when `kernel.dmesg_restrict=1`, or change console level
    ];
    sandbox.tryKeepUsers = true; # preserve CAP_SYSLOG when running as root, rather than entering a user namespace
  };
}
