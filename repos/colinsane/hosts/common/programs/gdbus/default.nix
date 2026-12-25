{ ... }:
{
  sane.programs.gdbus = {
    sandbox.whitelistDbus.user = true; # TODO: reduce  # XXX: maybe future users will also want system access
  };
}
