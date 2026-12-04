{ ... }: {
  # site snippets live outside the store so agent can add sites with `systemctl reload caddy`
  systemd.tmpfiles.rules = [
    "d /var/lib/agent-sites 0755 agent users -"
    "d /var/lib/agent-sites/caddy 0755 agent users -"
  ];

  services.caddy = {
    enable = true;
    extraConfig = ''
      import /var/lib/agent-sites/caddy/*.caddy
    '';
  };

  networking.firewall.allowedTCPPorts = [
    80
    443
  ];
  networking.firewall.allowedUDPPorts = [ 443 ];
}
