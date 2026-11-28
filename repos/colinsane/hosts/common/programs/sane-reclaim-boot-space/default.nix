{ ... }:
{
  sane.programs.sane-reclaim-boot-space.sandbox = {
    method = "bunpen";
    extraPaths = [ "/boot" ];
  };
}
