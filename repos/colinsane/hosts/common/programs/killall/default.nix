{ ... }:
{
  sane.programs.killall = {
    sandbox.keepPidsAndProc = true;
    sandbox.tryKeepUsers = true;
  };
}
