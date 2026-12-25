{ config, ... }:
{
  sane.programs.whalebird = {
    buildCost = 1;
    persist.byStore.private = [ ".config/Whalebird" ];
  };
}
