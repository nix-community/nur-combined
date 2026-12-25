{ ... }:
{
  sane.programs.net-tools = {
    # provides `arp`, `hostname`, `route`, `ifconfig`
    sandbox.net = "all";
    sandbox.capabilities = [
      "net_admin"
      "net_raw"
    ];
  };
}
