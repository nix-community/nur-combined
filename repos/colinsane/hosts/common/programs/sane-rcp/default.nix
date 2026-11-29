{ ... }:
{
  sane.programs.sane-rcp = {
    sandbox.enable = false; # it's just a thin wrapper around rsync, which is already sandboxed
    # but make sure rsync is always on PATH, so that we actually do get sandboxing :)
    suggestedPrograms = [ "rsync" ];
  };
}
