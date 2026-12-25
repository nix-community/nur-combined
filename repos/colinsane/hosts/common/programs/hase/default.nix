{ ... }:
{
  sane.programs.hase = {
    buildCost = 1;
    sandbox.net = "clearnet";
    sandbox.whitelistAudio = true;
    sandbox.whitelistDri = true;
    sandbox.whitelistWayland = true;
  };
}
