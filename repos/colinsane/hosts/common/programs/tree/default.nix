{ ... }:
{
  sane.programs.tree = {
    sandbox.autodetectCliPaths = "existing";
    sandbox.whitelistPwd = true;
    sandbox.tryKeepUsers = true;
    sandbox.capabilities = [ "dac_read_search" ];
  };
}
