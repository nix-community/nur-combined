{ ... }:
{
  sane.programs.sane-shutdown = {
    sandbox.method = "bunpen";
    sandbox.whitelistSystemctl = true;
  };
}
