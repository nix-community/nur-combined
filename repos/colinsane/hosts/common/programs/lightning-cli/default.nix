{ lib, pkgs, ... }:
{
  sane.programs.lightning-cli = {
    packageUnwrapped = pkgs.linkBinIntoOwnPackage pkgs.clightning "lightning-cli";
    sandbox.extraHomePaths = [
      ".lightning/bitcoin/lightning-rpc"
    ];
    # `lightning-cli` finds its RPC file via `~/.lightning/bitcoin/lightning-rpc`, to message the daemon
    fs.".lightning".symlink.target = "/var/lib/clightning";
  };
}
