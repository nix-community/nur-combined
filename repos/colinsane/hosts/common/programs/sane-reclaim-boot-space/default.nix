{ ... }:
{
  sane.programs.sane-reclaim-boot-space = {
    sandbox.method = "bunpen";
    sandbox.extraPaths = [ "/boot" ];
  };
}
