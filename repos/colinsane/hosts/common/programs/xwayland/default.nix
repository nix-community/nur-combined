{ ... }:
{
  sane.programs.xwayland = {
    sandbox.wrapperType = "inplace"; # consumers use it as a library (e.g. wlroots)
    sandbox.whitelistWayland = true; # just assuming this is needed
    sandbox.whitelistX = true;
    sandbox.whitelistDri = true; # would assume this gives better gfx perf
    sandbox.mesaCacheDir = ".cache/xwayland/mesa"; # TODO: is this the correct app-id?
  };
}
