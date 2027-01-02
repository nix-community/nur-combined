{ ... }:
{
  sane.programs.rm = {
    sandbox.autodetectCliPaths = "parent";
    # dac_override allows `sudo chmod 000 dir/file && sudo rm -rf dir`
    sandbox.capabilities = [ "dac_override" ];
    sandbox.tryKeepUsers = true;
  };
}
