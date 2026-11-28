{ ... }:
{
  sane.programs.sane-bt-rm.sandbox = {
    method = "bunpen";
    net = "clearnet";
    # TODO: migrate `transmission_passwd` to `secrets` api
    extraPaths = [ "/run/secrets/transmission_passwd" ];
  };
}
