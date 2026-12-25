{ ... }:
{
  sane.programs.erdtree = {
    sandbox.tryKeepUsers = true; # to keep user/group info when running as root
    sandbox.autodetectCliPaths = "existingDir";
    sandbox.whitelistPwd = true;
  };
}
