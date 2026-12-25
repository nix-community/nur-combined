{ ... }:
{
  sane.programs.space-cadet-pinball = {
    buildCost = 1;
    persist.byStore.plaintext = [ ".local/share/SpaceCadetPinball" ];
    sandbox.mesaCacheDir = ".cache/SpaceCadetPinball/mesa"; # TODO: is this the correct app-id?
    sandbox.whitelistAudio = true;
    sandbox.whitelistDri = true;
    sandbox.whitelistWayland = true;
  };
}
