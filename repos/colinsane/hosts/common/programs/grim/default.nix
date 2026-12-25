{ ... }:
{
  sane.programs.grim = {
    # N.B.: if the user doesn't specify an output path, `grim` will output to ~/Pictures (which isn't included in this sandbox)
    sandbox.autodetectCliPaths = "existingOrParent";
    sandbox.whitelistWayland = true;
  };
}
