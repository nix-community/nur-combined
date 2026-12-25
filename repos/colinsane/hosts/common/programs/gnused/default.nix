{ ... }:
{
  sane.programs.gnused = {
    sandbox.autodetectCliPaths = "existingFile";
    sandbox.whitelistPwd = true; # `-i` flag creates a temporary file in pwd (?) and then moves it.
  };
}
