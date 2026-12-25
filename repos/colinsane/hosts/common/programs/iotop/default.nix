{ ... }:
{
  sane.programs.iotop = {
    sandbox.capabilities = [ "net_admin" ];
    sandbox.keepPidsAndProc = true;
    sandbox.tryKeepUsers = true;
  };
}
