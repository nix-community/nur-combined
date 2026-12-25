{ ... }:
{
  sane.programs.unshare = {
    sandbox.enable = false; # it's a launcher: can't sandbox
  };
}
