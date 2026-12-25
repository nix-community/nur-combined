{ ... }:
{
  sane.programs.iftop = {
    sandbox.net = "all";
    sandbox.capabilities = [ "net_raw" ];
    sandbox.tryKeepUsers = true;
  };
}
