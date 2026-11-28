{ ... }:
{
  sane.programs.sane-bt-add.sandbox = {
    method = "bunpen";
    autodetectCliPaths = "existing"; # for adding a .torrent from disk
    net = "clearnet";
    # TODO: migrate `transmission_passwd` to `secrets` api
    extraPaths = [ "/run/secrets/transmission_passwd" ];
  };
}
