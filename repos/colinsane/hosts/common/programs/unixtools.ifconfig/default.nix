{ ... }:
{
  sane.programs."unixtools.ifconfig" = {
    sandbox.net = "all";
    # to support e.g. `sudo ifconfig eth0 down`
    sandbox.capabilities = [ "net_admin" ];
    sandbox.tryKeepUsers = true;
  };
}
