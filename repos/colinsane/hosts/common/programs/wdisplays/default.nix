{ ... }:
{
  sane.programs.wdisplays = {
    sandbox.mesaCacheDir = ".cache/wdisplays/mesa"; # TODO: is this the correct app-id?
    sandbox.whitelistWayland = true;
  };
}
