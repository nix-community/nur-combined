{ ... }:
{
  sane.programs.hitori = {
    # hitori rules:
    # - click to shade a tile
    # 1. no number may appear unshaded more than once in the same row/column
    # 2. no two shaded tiles can be direct N/S/E/W neighbors
    # - win once (1) and (2) are satisfied
    buildCost = 1;
    sandbox.whitelistWayland = true;
  };
}
