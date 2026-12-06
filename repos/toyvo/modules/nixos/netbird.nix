{ config, lib, ... }:
let
  cfg = config.nixcfg.netbird;
in
{
  options.nixcfg.netbird = {
    enable = lib.mkEnableOption "NetBird cloud client (wt0), enrolled with the shared setup key from sops";
    routingPeer = lib.mkEnableOption "NetBird routing peer features (forwarding, loose reverse-path) so this host can serve a NetBird network route";
  };

  # Declarative client via the nixpkgs module — NOT `netbird service install`
  # (imperative, invisible to the config). Hosts must import sops-nix.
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
      login.setupKeyFile = config.sops.secrets."netbird-setup-key".path;
      # Only a unit when sops runs via systemd; with the activation script
      # the unit doesn't exist ("Unit sops-install-secrets.service not
      # found") and secrets are in place before services start anyway.
      login.systemdDependencies = lib.optional config.sops.useSystemdActivation "sops-install-secrets.service";
    };
    services.netbird.useRoutingFeatures = lib.mkIf cfg.routingPeer "server";
    sops.secrets."netbird-setup-key" = { };
  };
}
