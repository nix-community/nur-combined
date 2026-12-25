{ ... }:
{
  sane.programs.hping = {
    sandbox.net = "all";
    sandbox.capabilities = [ "net_raw" ];
    sandbox.autodetectCliPaths = "existingFile"; # for sending packet data from file
    sandbox.tryKeepUsers = true;
  };
}
