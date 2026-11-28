{ ... }:
{
  sane.programs.sane-bt-search.sandbox = {
    method = "bunpen";
    net = "clearnet";
    # TODO: migrate `jackett_apikey` to `secrets` api
    extraPaths = [ "/run/secrets/jackett_apikey" ];
  };
}
