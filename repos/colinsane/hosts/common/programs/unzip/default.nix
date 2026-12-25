{ ... }:
{
  sane.programs.unzip = {
    sandbox.autodetectCliPaths = "existingOrParent";
    sandbox.whitelistPwd = true;
  };
}
