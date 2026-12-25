{ ... }:
{
  sane.programs.networkmanagerapplet = {
    sandbox.whitelistWayland = true;
    sandbox.whitelistDbus.system = true;
  };
}
