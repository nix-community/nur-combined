{ ... }:
{
  sane.programs.swappy = {
    sandbox.autodetectCliPaths = "existingFileOrParent";
    sandbox.whitelistWayland = true;
  };
}
