{ ... }:
{
  sane.programs.readlink = {
    sandbox.autodetectCliPaths = "existing"; # TODO(2026-12-30): existingFile?
  };
}
