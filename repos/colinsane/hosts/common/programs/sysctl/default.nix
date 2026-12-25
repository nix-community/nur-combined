# AKA `unixtools.sysctl`
{ ... }:
{
  sane.programs.sysctl = { }; # XXX: probably not sandboxed correctly for sysctl writes; only for reads
}
