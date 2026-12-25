{ ... }:
{
  sane.programs.sox = {
    sandbox.autodetectCliPaths = "existingFileOrParent";
    sandbox.whitelistAudio = true;
  };
}
