{ ... }:
{
  sane.programs.ifconfig = {
    # packageUnwrapped = pkgs.unixtools.ifconfig;  # XXX(2026-12-25): broken net counters; see <https://github.com/NixOS/nixpkgs/issues/432750>
    sandbox.net = "all";
    # to support e.g. `sudo ifconfig eth0 down`
    sandbox.capabilities = [ "net_admin" ];
    sandbox.tryKeepUsers = true;
  };
}
