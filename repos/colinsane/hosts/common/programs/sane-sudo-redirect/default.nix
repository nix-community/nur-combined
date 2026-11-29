{ ... }:
{
  # if `tee` isn't trustworthy we have bigger problems
  sane.programs.sane-sudo-redirect = {
    sandbox.enable = false;
  };
}
