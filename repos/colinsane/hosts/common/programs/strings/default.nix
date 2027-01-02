{ ... }:
{
  sane.programs.strings = {
    # sandbox.wrapperType = "inplace"; # trivial package; cheaper to wrap in place
    sandbox.autodetectCliPaths = "existingFile";
  };
}
