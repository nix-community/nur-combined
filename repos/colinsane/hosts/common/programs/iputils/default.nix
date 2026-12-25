{ ... }:
{
  sane.programs.iputils = {
    # iputils provides `ping` (and arping, clockdiff, tracepath)
    sandbox.net = "all";
    sandbox.capabilities = [ "net_raw" ];
    sandbox.tryKeepUsers = true; # for `sudo arping 10.78.79.1`
  };
}
