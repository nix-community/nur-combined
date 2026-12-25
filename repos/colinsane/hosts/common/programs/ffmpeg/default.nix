{ ... }:
{
  sane.programs.ffmpeg = {
    buildCost = 1;
    sandbox.autodetectCliPaths = "existingFileOrParent"; # it outputs uncreated files -> parent dir needs mounting
  };
}
