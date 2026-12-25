{ ... }:
{
  sane.programs.dtc = {
    # dtc -o may write a file, so needs directory access
    sandbox.autodetectCliPaths = "existingFileOrParent";
  };
}
