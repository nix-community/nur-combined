{ ... }:
{
  sane.programs.free = {
    # /proc/meminfo is the same in the sandbox's default procfs as in the root ns
    # sandbox.extraPaths = [ "/proc/meminfo" ];
  };
}
