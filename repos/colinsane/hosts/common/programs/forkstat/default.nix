{ ... }:
{
  sane.programs.forkstat = {
    sandbox.keepPidsAndProc = true;
    sandbox.tryKeepUsers = true;
    sandbox.net = "all"; # it errors without this, wish i knew why
  };
}
