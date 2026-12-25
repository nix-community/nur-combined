{ ... }:
{
  sane.programs.gnome-calculator = {
    buildCost = 1;
    sandbox.mesaCacheDir = ".cache/gnome-calculator/mesa"; # TODO: is this the correct app-id?
    sandbox.whitelistWayland = true;
  };
}
