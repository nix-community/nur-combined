{ ... }:
{
  sane.programs.sane-bt-search = {
    sandbox.method = "bunpen";
    sandbox.net = "clearnet";
    # TODO: migrate `jackett_apikey` to `secrets` api
    sandbox.extraPaths = [ "/run/secrets/jackett_apikey" ];
  };
}
