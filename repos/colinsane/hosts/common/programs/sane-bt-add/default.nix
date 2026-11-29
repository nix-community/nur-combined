{ ... }:
{
  sane.programs.sane-bt-add = {
    sandbox.method = "bunpen";
    sandbox.autodetectCliPaths = "existing"; # for adding a .torrent from disk
    sandbox.net = "clearnet";
    # TODO: migrate `transmission_passwd` to `secrets` api
    sandbox.extraPaths = [ "/run/secrets/transmission_passwd" ];
  };
}
