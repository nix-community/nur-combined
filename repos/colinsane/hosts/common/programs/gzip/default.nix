{ ... }:
{
  sane.programs.gzip = {
    # to support implicit targets, e.g. `gzip path/to/foo` -> writes `path/to/foo.gz`
    sandbox.autodetectCliPaths = "parent";
  };
}
