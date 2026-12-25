{ ... }:
{
  sane.programs.powertop = {
    sandbox.capabilities = [
      "ipc_lock"
      "sys_admin"
    ];
    sandbox.tryKeepUsers = true;
    sandbox.extraPaths = [
      "/proc"
      "/sys/class"
      "/sys/devices"
      "/sys/kernel"
    ];
  };
}
