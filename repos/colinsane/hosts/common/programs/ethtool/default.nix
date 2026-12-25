{ ... }:
{
  sane.programs.ethtool = {
    sandbox.capabilities = [ "net_admin" ];
    sandbox.net = "all";
    sandbox.tryKeepUsers = true;
  };
}
