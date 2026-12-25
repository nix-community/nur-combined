{ ... }:
{
  sane.programs.nvme-cli = {
    # `nvme list`
    sandbox.extraPaths = [
      "/sys/devices"
      "/sys/class/nvme"
      "/sys/class/nvme-subsystem"
      "/sys/class/nvme-generic"
      "/dev"
    ];
    # nvme-cli.sandbox.capabilities = [ "sys_rawio" ];
  };
}
