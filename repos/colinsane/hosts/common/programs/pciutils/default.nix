{ ... }:
{
  sane.programs.pciutils = {
    sandbox.extraPaths = [
      "/sys/bus/pci"
      "/sys/devices"
    ];
  };
}
