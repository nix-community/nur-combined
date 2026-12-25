{ ... }:
{
  sane.programs.tokodon = {
    buildCost = 1;
    persist.byStore.private = [ ".cache/KDE/tokodon" ];
  };
}
