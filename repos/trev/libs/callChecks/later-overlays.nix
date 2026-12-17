# a check file asking for attributes that overlays after the libs add or change
{
  hello,
  mkUvEnv,
  pkgs,
  project-marker,
  trev,
}:
{
  inherit
    hello
    mkUvEnv
    pkgs
    project-marker
    trev
    ;
}
