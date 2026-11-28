{ ... }:
{
  sane.programs.sane-date-set.sandbox = {
    method = "bunpen";
    whitelistSystemctl = true;
    # TODO: with the right polkit integration, wouldn't need superuser privs
    capabilities = [
      "sys_admin"
    ];
    tryKeepUsers = true;
  };
}
