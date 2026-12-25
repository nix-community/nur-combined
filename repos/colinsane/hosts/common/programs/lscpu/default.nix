{ ... }:
{
  sane.programs.lscpu = {
    sandbox.extraPaths = [
      # "/proc/cpuinfo" # /proc/cpuinfo is the same in the sandbox's default procfs as in the root ns
      "/sys/devices/system/cpu"
    ];
  };
}
