{ ... }:
{
  sane.programs.lua-language-server = {
    buildCost = 1;
    sandbox.whitelistPwd = true;
  };
}
