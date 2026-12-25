{ ... }:
{
  sane.programs.electrum = {
    buildCost = 1;
    sandbox.net = "all"; # TODO: probably want to make this run behind a VPN, always
    sandbox.whitelistWayland = true;
    persist.byStore.ephemeral = [ ".electrum" ]; # TODO: use XDG dirs!
  };
}
