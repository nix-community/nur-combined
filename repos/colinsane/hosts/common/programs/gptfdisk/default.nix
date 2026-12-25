{ ... }:
{
  sane.programs.gptfdisk = {
    sandbox.extraPaths = [
      "/dev"
    ];
    sandbox.autodetectCliPaths = "existing"; # sometimes you'll use gdisk on a device file.
  };
}
