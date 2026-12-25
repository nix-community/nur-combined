{ ... }:
{
  sane.programs.nmon = {
    sandbox.keepPidsAndProc = true;
    sandbox.net = "all";
  };
}
