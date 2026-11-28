{ ... }:
{
  sane.programs.sane-bt-show.sandbox = {
    method = "bunpen";
    net = "clearnet";
    # TODO: migrate `transmission_passwd` to `secrets` api
    extraPaths = [ "/run/secrets/transmission_passwd" ];
  };
}
