{ ... }:
{
  sane.programs.sane-tag-media.suggestedPrograms = [
    "exiftool" # for (slightly) better sandboxing than default exiftool
  ];
  sane.programs.sane-tag-media.sandbox = {
    method = "bunpen";
    autodetectCliPaths = "existing";
    whitelistPwd = true; # for music renaming
  };
}
