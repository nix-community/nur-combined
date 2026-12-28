{ ... }:
{
  sane.programs.sox_ng = {
    sandbox.autodetectCliPaths = "existingFileOrParent";
    sandbox.whitelistAudio = true;
  };
}
