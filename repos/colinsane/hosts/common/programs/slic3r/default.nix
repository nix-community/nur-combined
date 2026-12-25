{ ... }:
{
  sane.programs.slic3r = {
    # printer/filament settings
    buildCost = 1;
    # slic3r.persist.byStore.plaintext = [
    #   ".Slic3r"  # printer/filament settings
    # ];
    sandbox.autodetectCliPaths = "existingFileOrParent"; # slic3r <my-file>.stl -o <out>.gcode
  };
}
