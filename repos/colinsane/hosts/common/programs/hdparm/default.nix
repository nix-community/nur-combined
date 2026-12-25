{ ... }:
{
  sane.programs.hdparm = {
    # hdparm: has to be run as sudo. e.g. `sudo hdparm -i /dev/sda`
    sandbox.autodetectCliPaths = "existingFile";
    sandbox.tryKeepUsers = true;
  };
}
