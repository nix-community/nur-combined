{ ... }:
{
  sane.programs.mesonlsp = {
    sandbox.whitelistPwd = true; # TODO: does mesonlsp benefit from this?
  };
}
