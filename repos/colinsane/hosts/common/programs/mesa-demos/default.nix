{ ... }:
{
  sane.programs.mesa-demos = {
    sandbox.whitelistDri = true;
    sandbox.whitelistWayland = true;
    sandbox.whitelistX = true;
  };
}
