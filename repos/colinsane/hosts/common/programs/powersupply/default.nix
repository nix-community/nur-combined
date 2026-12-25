{ ... }:
{
  sane.programs.powersupply = {
    sandbox.whitelistWayland = true;
    sandbox.extraPaths = [
      "/sys/class/power_supply"
      "/sys/devices"
    ];
  };
}
