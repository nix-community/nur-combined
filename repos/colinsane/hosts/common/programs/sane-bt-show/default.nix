{ ... }:
{
  sane.programs.sane-bt-show = {
    sandbox.method = "bunpen";
    sandbox.net = "clearnet";
    # TODO: migrate `transmission_passwd` to `secrets` api
    sandbox.extraPaths = [ "/run/secrets/transmission_passwd" ];
  };
}
