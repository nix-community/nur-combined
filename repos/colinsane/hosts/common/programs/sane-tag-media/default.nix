{ ... }:
{
  sane.programs.sane-tag-media = {
    suggestedPrograms = [
      "exiftool" # for (slightly) better sandboxing than default exiftool
    ];
    sandbox.method = "bunpen";
    sandbox.autodetectCliPaths = "existing";
    sandbox.whitelistPwd = true; # for music renaming
  };
}
