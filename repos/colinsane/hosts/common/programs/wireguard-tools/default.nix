{ ... }:
{
  sane.programs.wireguard-tools = {
    # `wg`, `wg-quick`
    sandbox.net = "all";
    sandbox.capabilities = [ "net_admin" ];
    sandbox.tryKeepUsers = true;
  };
}
