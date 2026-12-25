{ ... }:
{
  sane.programs.gnutar = {
    # to support `tar -xf /path/to/archive.tar` (extracts into the working directory)
    sandbox.whitelistPwd = true;
    # to support `tar -cf /some/existing/dir/newly-created-archive.tar dir/` (tar does not create leading directories)
    sandbox.autodetectCliPaths = "existingOrParent";
  };
}
