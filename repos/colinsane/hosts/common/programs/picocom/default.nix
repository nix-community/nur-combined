{ ... }:
{
  sane.programs.picocom = {
    # e.g. `picocom -b 115200 /dev/ttyUSB0`
    sandbox.autodetectCliPaths = "existingFile";
  };
}
