{ ... }:
{
  sane.programs.pavucontrol = {
    sandbox.whitelistAudio = true;
    sandbox.whitelistDri = true; # to be a little more responsive
    sandbox.whitelistWayland = true;
    sandbox.mesaCacheDir = ".cache/pavucontrol/mesa";
  };
}
