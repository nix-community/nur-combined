{ ... }:
{
  sane.programs.sane-reboot.sandbox = {
    method = "bunpen";
    whitelistSystemctl = true;
    capabilities = [
      "sys_admin"
    ];
    tryKeepUsers = true; # allow `sudo sane-reboot`, for the case where the service manager is unreachable
  };
}
