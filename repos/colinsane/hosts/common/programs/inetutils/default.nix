{ ... }:
{
  sane.programs.inetutils = {
    # inetutils: ping, ifconfig, hostname, traceroute, whois, ....
    # N.B.: inetutils' `ping` is shadowed by iputils' ping (by nixos, intentionally).
    sandbox.net = "all";
    sandbox.capabilities = [ "net_raw" ]; # for `sudo traceroute google.com`
    sandbox.tryKeepUsers = true;
  };
}
