{ ... }:
{
  sane.programs.gimp = {
    buildCost = 1;
    sandbox.whitelistX = true;
    sandbox.whitelistWayland = true;
    sandbox.extraHomePaths = [
      "Pictures/albums"
      "Pictures/cat"
      "Pictures/from"
      "Pictures/Photos"
      "Pictures/Screenshots"
      "Pictures/servo-macros"
      "dev"
      "ref"
      "tmp"
    ];
    sandbox.autodetectCliPaths = true;
    sandbox.extraPaths = [
      "/tmp" # "Cannot open display:" if it can't mount /tmp 👀
    ];
    suggestedPrograms = [
      "xwayland" # XXX(2024-11-10): version 3.0 should support wayland, but not 2.x
    ];
  };
}
