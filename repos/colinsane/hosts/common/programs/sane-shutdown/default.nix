{ ... }:
{
  sane.programs.sane-shutdown.sandbox = {
    method = "bunpen";
    whitelistSystemctl = true;
  };
}
