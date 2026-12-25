{ ... }:
{
  sane.programs.kill = {
    sandbox.keepPidsAndProc = true;
    sandbox.tryKeepUsers = true;
  };
}
