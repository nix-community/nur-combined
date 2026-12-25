{ ... }:
{
  sane.programs.sane-cast = {
    sandbox.net = "clearnet";
    sandbox.autodetectCliPaths = "existingFile";
    sandbox.whitelistAudio = true; # for sblast audio casting
    suggestedPrograms = [
      "go2tv"
      "sblast"
    ];
  };
}
