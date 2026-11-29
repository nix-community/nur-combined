{ ... }:
{
  sane.programs.sane-stop-all-servo = {
    sandbox.whitelistSystemctl = true;
  };
}
