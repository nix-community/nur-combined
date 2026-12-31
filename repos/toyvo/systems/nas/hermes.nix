# Hermes agent on the nas (dashboard backend on the built-in
# hermes-agent module) plus its systemd unit overrides. Extracted from
# configuration.nix. The `agent.env` secretspec template it consumes
# stays in configuration.nix's services.secretspec.templates.
{
  config,
  homelab,
  lib,
  ...
}:
let
  inherit (config.networking) hostName;
in
{
  services.hermes-agent = {
    enable = true;
    user = "agent";
    group = "agent";
    createUser = false;
    # Built-in dashboard backend (replaces the old custom services.hermes-dashboard
    # module, which passed the now-dead `--insecure` flag). Runs
    # `hermes dashboard --host 0.0.0.0 --port 9119` as hermes-backend.service.
    # A non-loopback bind engages the dashboard auth gate, satisfied below by
    # native OIDC against Authentik (self-hosted provider).
    backend = {
      mode = "dashboard";
      host = "0.0.0.0";
      port = homelab.${hostName}.services.hermes_dashboard.port;
    };
    settings = {
      model = {
        # see https://models.dev/?search=opencode&sort=output-costper&order=asc if considering different models, same api key, but url is different https://opencode.ai/zen/v1 vs https://opencode.ai/zen/go/v1
        default = "muse-ember-1.1";
        provider = "opencode-go";
        base_url = "https://opencode.ai/zen/go/v1";
        api_mode = "chat_completions";
      };
      toolsets = [ "hermes-cli" ];
      display.personality = "kawaii";
      dashboard = {
        # Public URL behind the router Traefik edge. Its hostname is
        # trusted by the Host/Origin guards and it builds the OIDC
        # redirect_uri (https://hermes.diekvoss.net/auth/callback).
        public_url = "https://hermes.diekvoss.net";
        # Trust X-Forwarded-Proto/-Host from the router reverse proxy.
        trusted_proxies = [ homelab.router.ip ];
        oauth.self_hosted = {
          issuer = "https://auth.diekvoss.net/application/o/hermes/";
          # Client ID from the Authentik OAuth2/OIDC provider (slug
          # hermes). Fill in after creating it in the Authentik UI.
          client_id = "2YLxUNkZnHxrwSK2LzpeQ4YUUv1UkIOcODQmAcRQ";
          scopes = "openid profile email";
        };
      };
    };
    stateDir = "/mnt/POOL/agent";
    # agent.env must also export HERMES_DASHBOARD_OIDC_CLIENT_SECRET (the
    # confidential-client secret from the Authentik provider); env wins over
    # config.yaml and keeps the secret out of the world-readable store.
    environmentFiles = [ config.services.secretspec.templates."agent.env".path ];
    environment = {
      API_SERVER_HOST = "0.0.0.0";
      WIKI_PATH = "/mnt/POOL/agent/wiki";
    };
    addToSystemPackages = true;
  };
  # Allow hermes-agent to use sudo for nixos-rebuild (upstream sets NoNewPrivileges=true)
  systemd.services.hermes-agent.serviceConfig.NoNewPrivileges = lib.mkForce false;

  # Expand PATH for hermes services so spawned terminals/shells have access to
  # system packages (nix, nixos-rebuild, git, etc.) and hermes's home-manager profile.
  # The upstream units hardcode PATH to only coreutils/findutils/gnugrep/gnused/systemd.
  # Appending a later Environment=PATH=... directive overrides the earlier one in systemd.
  systemd.services.hermes-agent.serviceConfig.Environment = [
    "PATH=/run/current-system/sw/bin:/nix/var/nix/profiles/default/bin:/etc/profiles/per-user/agent/bin:/mnt/POOL/agent/.nix-profile/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"
  ];

}
