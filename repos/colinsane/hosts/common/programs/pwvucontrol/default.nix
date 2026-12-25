{ ... }:
{
  sane.programs.pwvucontrol = {
    buildCost = 1;
    sandbox.whitelistAudio = true;
    sandbox.whitelistDri = true; # else perf on moby is unusable
    sandbox.whitelistWayland = true;
    sandbox.mesaCacheDir = ".cache/pwvucontrol/mesa"; # TODO: is this the correct app-id?
  };
}
