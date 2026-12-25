{ ... }:
{
  sane.programs.ddrescue = {
    sandbox.autodetectCliPaths = "existingOrParent";
    sandbox.tryKeepUsers = true;
  };
}
