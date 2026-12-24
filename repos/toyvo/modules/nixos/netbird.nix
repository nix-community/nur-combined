{ config, lib, ... }:
let
  cfg = config.nixcfg.netbird;
in
{
  options.nixcfg.netbird = {
    enable = lib.mkEnableOption "NetBird cloud client (wt0), enrolled with the shared setup key from SecretSpec";
    routingPeer = lib.mkEnableOption "NetBird routing peer features (forwarding, loose reverse-path) so this host can serve a NetBird network route";
  };

  # Declarative client via the nixpkgs module — NOT `netbird service install`
  # (imperative, invisible to the config). Hosts must enable the
  # secretspec system module with NETBIRD_SETUP_KEY in their manifest.
  config = lib.mkIf cfg.enable {
    services.netbird.clients.wt0 = {
      # Historical (51820 was the manual wg0); kept so enrolled peers'
      # endpoints don't change.
      port = 51821;
      autoStart = true;
      # Explicit so `netbird-wt0 up` moves a client still holding an old
      # management URL in its config.json.
      environment.NB_MANAGEMENT_URL = "https://api.netbird.io:443";
      login.enable = true;
      login.setupKeyFile = config.services.secretspec.secrets.NETBIRD_SETUP_KEY.path;
      login.systemdDependencies = [ "secretspec.service" ];
    };
    services.netbird.useRoutingFeatures = lib.mkIf cfg.routingPeer "server";
  };
}
