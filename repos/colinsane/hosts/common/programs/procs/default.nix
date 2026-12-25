{ ... }:
{
  sane.programs.procs = {
    sandbox.keepPidsAndProc = true;
    sandbox.tryKeepUsers = true; # if running as root, keep the user namespace so it can render usernames
    sandbox.capabilities = [ "setfcap" ]; # this seems wrong, but when running as root without it, it fails
  };
}
