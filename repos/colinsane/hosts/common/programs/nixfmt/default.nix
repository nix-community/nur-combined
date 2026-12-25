{ ... }:
{
  sane.programs.nixfmt = {
    sandbox.autodetectCliPaths = "existingDirOrParent"; # it formats via rename
  };
}
