{ ... }:
{
  sane.programs.fatresize = {
    sandbox.autodetectCliPaths = "parent"; # /dev/sda1 -> needs /dev/sda
    sandbox.tryKeepUsers = true;
  };
}
