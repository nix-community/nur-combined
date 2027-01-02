{ ... }:
{
  sane.programs.unlink = {
    sandbox.autodetectCliPaths = "parent";
    # tryKeepUsers + dac_override allows `sudo chmod 000 dir && sudo unlink dir/file`
    sandbox.capabilities = [ "dac_override" ];
    sandbox.tryKeepUsers = true;
  };
}
