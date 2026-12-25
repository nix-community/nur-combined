# AKA `unixtools.ps`
{ ... }:
{
  sane.programs.ps = {
    sandbox.keepPidsAndProc = true;
  };
}
