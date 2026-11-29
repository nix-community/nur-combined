{ ... }:
{
  sane.programs.sane-date-set = {
    sandbox.method = "bunpen";
    sandbox.whitelistSystemctl = true;
    # TODO: with the right polkit integration, wouldn't need superuser privs
    sandbox.capabilities = [
      "sys_admin"
    ];
    sandbox.tryKeepUsers = true;
  };
}
