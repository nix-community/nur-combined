# AKA `unixtools.xxd`
{ ... }:
{
  sane.programs.xxd = {
    sandbox.autodetectCliPaths = "existingFile";
  };
}
