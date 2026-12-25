{ ... }:
{
  sane.programs.snapper = {
    sandbox.tryKeepUsers = true;
    sandbox.whitelistDbus.system = true; # all `snapper` does is speak to the daemon, via dbus
  };
}
