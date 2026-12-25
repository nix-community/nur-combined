{ ... }:
{
  sane.programs.zstd = {
    # to support implicit targets, e.g. `zstd path/to/foo` -> writes `path/to/foo.zst`
    sandbox.autodetectCliPaths = "parent";
  };
}
