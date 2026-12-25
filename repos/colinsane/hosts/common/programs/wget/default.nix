{ ... }:
{
  sane.programs.wget = {
    sandbox.net = "all";
    sandbox.whitelistPwd = true; # saves to pwd by default
  };
}
