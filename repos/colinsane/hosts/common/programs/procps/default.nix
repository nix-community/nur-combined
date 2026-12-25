{ ... }:
{
  sane.programs.procps = {
    # procps: free, pgrep, pidof, pkill, ps, pwait, top, uptime, couple others
    sandbox.keepPidsAndProc = true;
  };
}
