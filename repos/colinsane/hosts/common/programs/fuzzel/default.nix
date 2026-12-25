{ ... }:
{
  sane.programs.fuzzel = {
    sandbox.whitelistWayland = true;
    persist.byStore.private = [
      # this is a file of recent selections
      {
        path = ".cache/fuzzel";
        type = "file";
      }
    ];
  };
}
