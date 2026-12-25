{ ... }:
{
  sane.programs.shattered-pixel-dungeon = {
    buildCost = 1;
    persist.byStore.plaintext = [
      ".local/share/.shatteredpixel/shattered-pixel-dungeon"
    ];
    sandbox.whitelistAudio = true;
    sandbox.whitelistDri = true;
    sandbox.whitelistWayland = true;
    sandbox.mesaCacheDir = ".cache/.shatteredpixel/mesa";
  };
}
