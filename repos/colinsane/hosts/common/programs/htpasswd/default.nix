{ ... }:
{
  sane.programs.htpasswd = {
    sandbox.autodetectCliPaths = "existingFileOrParent"; # for -c; creating passwd files
  };
}
