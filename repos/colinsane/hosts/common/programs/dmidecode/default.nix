{ ... }:
{
  sane.programs.dmidecode = {
    sandbox.extraPaths = [ "/sys/firmware/dmi" ];
  };
}
