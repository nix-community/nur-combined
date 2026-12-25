{ ... }:
{
  sane.programs.evtest = {
    sandbox.autodetectCliPaths = "existingFile"; # `evtest /dev/foo` to monitor events for a specific device
    sandbox.extraPaths = [
      "/dev/input"
    ];
  };
}
