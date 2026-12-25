{ config, ... }:
{
  sane.programs.delfin = {
    buildCost = 1;
    sandbox.whitelistAudio = true;
    sandbox.whitelistDbus.user = true; # TODO: reduce  # else `mpris` plugin crashes the player
    sandbox.whitelistDri = true;
    sandbox.whitelistWayland = true;
    sandbox.net = "clearnet";
    # auth token, preferences
    persist.byStore.private = [ ".config/delfin" ];
  };
}
