{ ... }:
{
  sane.programs.iw = {
    sandbox.net = "all";
    sandbox.capabilities = [ "net_admin" ];
    sandbox.tryKeepUsers = true;
  };
}
