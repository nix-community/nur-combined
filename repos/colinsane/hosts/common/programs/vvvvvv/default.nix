{ ... }:
{
  sane.programs.vvvvvv = {
    buildCost = 1;
    sandbox.whitelistAudio = true;
    sandbox.whitelistDri = true; # playable without, but burns noticably more CPU
    sandbox.whitelistWayland = true;
    sandbox.mesaCacheDir = ".cache/VVVVVV/mesa";
    persist.byStore.plaintext = [ ".local/share/VVVVVV" ];
  };
}
