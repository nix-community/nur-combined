{ ... }:
{
  sane.programs.sane-reboot = {
    sandbox.method = "bunpen";
    sandbox.whitelistSystemctl = true;
    sandbox.capabilities = [
      "sys_admin"
    ];
    sandbox.tryKeepUsers = true; # allow `sudo sane-reboot`, for the case where the service manager is unreachable
  };
}
