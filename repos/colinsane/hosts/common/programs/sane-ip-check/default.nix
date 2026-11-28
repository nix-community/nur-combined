{ ... }:
{
  sane.programs.sane-ip-check.sandbox = {
    method = "bunpen";
    net = "all";
  };
}
