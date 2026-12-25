{ ... }:
{
  sane.programs.systemctl = {
    sandbox.whitelistSystemctl = true;
    # for `sudo systemctl edit --runtime FOO`
    sandbox.capabilities = [
      "cap_dac_override"
      "cap_sys_admin"
    ];
    sandbox.keepPidsAndProc = true;
  };
}
