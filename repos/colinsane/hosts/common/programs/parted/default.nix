{ ... }:
{
  sane.programs.parted = {
    sandbox.extraPaths = [
      "/dev"
    ];
    sandbox.autodetectCliPaths = "existing"; # sometimes you'll use parted on a device file.
  };
}
