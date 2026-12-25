{ ... }:
{
  sane.programs.gnome-2048 = {
    buildCost = 1;
    sandbox.whitelistWayland = true;
    sandbox.mesaCacheDir = ".cache/gnome-2048/mesa";
    persist.byStore.plaintext = [ ".local/share/gnome-2048/scores" ];
  };
}
