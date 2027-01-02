{ ... }:
{
  sane.programs.rsync = {
    sandbox.net = "clearnet";
    sandbox.autodetectCliPaths = "existingOrParent";
    sandbox.tryKeepUsers = true; # if running as root, keep the user namespace so that `-a` can set the correct owners, etc
    sandbox.whitelistPwd = true; # if DESTINATION is omitted, rsync copies to the current directory
    sandbox.whitelistSsh = true;
  };
}
