{ ... }:
{
  sane.programs.gawk = {
    sandbox.wrapperType = "inplace"; # /share/gawk libraries refer to /libexec
    sandbox.autodetectCliPaths = "existingFile";
  };
}
