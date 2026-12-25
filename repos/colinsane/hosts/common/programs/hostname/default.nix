{ ... }:
{
  sane.programs.hostname = {
    # support: `hostname -F /path/to/host.txt`, which sets the machine's hostname
    sandbox.autodetectCliPaths = "existing";
    sandbox.capabilities = [
      "sys_admin"
    ];
    sandbox.keepUts = true;
    sandbox.tryKeepUsers = true;
    # support: `hostname --all-ip-addresses` (`hostname -I`)
    sandbox.net = "all";
  };
}
