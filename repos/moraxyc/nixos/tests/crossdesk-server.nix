{
  pkgs,
  ...
}:

pkgs.testers.runNixOSTest {
  name = "crossdesk-server";

  nodes = {
    server =
      { config, ... }:
      {
        imports = [ ../modules/services/networking/crossdesk-server.nix ];

        services.crossdesk-server = {
          enable = true;
          package = pkgs.crossdesk-server;
          settings.EXTERNAL_IP = config.networking.primaryIPAddress;
          openFirewall = true;
          authSecretFile = pkgs.writeText "crossdesk-turn-secret" "test-secret";
          environmentFile = pkgs.writeText "crossdesk-server.env" ''
            ADMIN_USERNAME=admin
            ADMIN_PASSWORD=test-password
          '';
          coturn.enable = true;
          configureNginx = true;
          domain = "server";
        };

        # Also test the signaling port directly; openFirewall opens only nginx here
        networking.firewall.allowedTCPPorts = [ 9099 ];
      };

    client = {
      environment.systemPackages = [
        pkgs.coturn
        pkgs.curl
        pkgs.openssl
      ];
    };
  };

  testScript = ''
    start_all()

    server.wait_for_unit("crossdesk-server.service")
    server.wait_for_open_port(9099)
    server.wait_for_unit("coturn.service")
    server.wait_for_open_port(3478)

    with subtest("self-signed certificate is trusted through its root"):
        root = server.succeed("cat /var/lib/crossdesk/certs/api.crossdesk.cn_root.crt")
        client.succeed(f"echo '{root}' > /tmp/root.crt")
        client.succeed(
            "openssl s_client -connect server:9099 -CAfile /tmp/root.crt"
            " -verify_ip 192.168.1.2 -verify_return_error < /dev/null"
        )

    with subtest("admin dashboard is served"):
        client.succeed("curl --fail --cacert /tmp/root.crt -o /tmp/admin.html https://192.168.1.2:9099/admin")
        client.succeed("grep -q CrossDesk /tmp/admin.html")

    with subtest("nginx proxies to the signaling port"):
        server.wait_for_unit("nginx.service")
        client.succeed("curl --fail -o /tmp/proxied.html http://server/admin")
        client.succeed("grep -q CrossDesk /tmp/proxied.html")

    with subtest("coturn answers STUN"):
        client.succeed("turnutils_stunclient server")

    with subtest("coturn reads the shared secret"):
        server.succeed("grep -q '^static-auth-secret=test-secret$' /run/coturn/turnserver.cfg")
  '';
}
