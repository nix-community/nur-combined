{ ... }:
{
  sane.programs.wirelesstools = {
    # provides `iwconfig`, `iwlist`, `iwpriv`, ...
    sandbox.net = "all";
    sandbox.capabilities = [ "net_admin" ];
    sandbox.tryKeepUsers = true;
  };
}
