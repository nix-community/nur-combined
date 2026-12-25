{ lib, ... }:
{
  sane.programs.clightning-sane = {
    sandbox.extraPaths = [
      "/var/lib/clightning/bitcoin/lightning-rpc"
    ];
  };
}
