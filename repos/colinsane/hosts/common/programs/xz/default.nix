{ ... }:
{
  sane.programs.xz = {
    # to support implicit targets, e.g. `xz path/to/foo` -> writes `path/to/foo.xz`
    sandbox.autodetectCliPaths = "parent";
  };
}
