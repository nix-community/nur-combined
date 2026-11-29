{ ... }:
{
  sane.programs.sane-ip-check = {
    sandbox.method = "bunpen";
    sandbox.net = "all";
  };
}
