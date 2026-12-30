# Boots two VMs and sends requests through the tunnels between them. The service
# is heavily sandboxed, and a setting that breaks ssh only shows when it runs.
{ pkgs }:
let
  keys = import "${pkgs.path}/nixos/tests/ssh-keys.nix" pkgs;

  # A web server that can only be reached from its own machine.
  localPage =
    { port, text }:
    {
      wantedBy = [ "multi-user.target" ];
      serviceConfig.ExecStart = "${pkgs.darkhttpd}/bin/darkhttpd ${pkgs.writeTextDir "index.html" text} --addr 127.0.0.1 --port ${toString port}";
    };
in
{
  autossh-tunnels = pkgs.testers.runNixOSTest {
    name = "autossh-tunnels";
    globalTimeout = 5 * 60;

    nodes.server = {
      services.openssh = {
        enable = true;
        ports = [ 2222 ];
        hostKeys = [ ];
        settings.HostKey = "/etc/ssh/host-key";
      };
      environment.etc."ssh/host-key" = {
        source = keys.snakeOilPrivateKey;
        mode = "0400";
      };
      users.users.tunnel = {
        isNormalUser = true;
        openssh.authorizedKeys.keys = [ keys.snakeOilEd25519PublicKey ];
      };
      systemd.services.page = localPage {
        port = 3001;
        text = "from the server";
      };
    };

    nodes.client =
      let
        session = {
          user = "tunnel";
          host = "server";
          port = 2222;
          secretKey = "/etc/tunnel-key";
        };
      in
      {
        imports = [ ../. ];
        environment.etc."tunnel-key" = {
          source = keys.snakeOilEd25519PrivateKey;
          mode = "0400";
          user = "autossh";
        };
        programs.ssh.knownHosts."[server]:2222".publicKey = keys.snakeOilPublicKey;
        systemd.services.page = localPage {
          port = 3000;
          text = "from the client";
        };

        services.autosshTunnels.sessions.server = session // {
          tunnels = [
            {
              localPort = 8080;
              remotePort = 3000;
              reverse = true;
            }
            {
              localPort = 8080;
              remotePort = 3001;
            }
            {
              localAddress = "127.1.1.1";
              localPort = 8081;
              remotePort = 3001;
            }
          ];
        };

        # On its own, as a port that cannot be bound ends the whole session.
        services.autosshTunnels.sessions.low-port = session // {
          tunnels = [
            {
              localPort = 80;
              remotePort = 3001;
            }
          ];
        };
      };

    testScript = ''
      def assert_page(machine, url, text):
          machine.wait_until_succeeds(f"curl -sSfg --max-time 5 {url} | grep -Fx '{text}'", timeout=60)


      def assert_tunnels_work():
          assert_page(client, "http://127.0.0.1:8080", "from the server")
          assert_page(server, "http://127.0.0.1:8080", "from the client")


      start_all()
      server.wait_for_unit("multi-user.target")
      client.wait_for_unit("multi-user.target")

      with subtest("Local and reverse tunnels carry traffic"):
          assert_tunnels_work()

      with subtest("A tunnel listens on the given address only"):
          assert_page(client, "http://127.1.1.1:8081", "from the server")
          client.fail("curl -sSf --max-time 5 http://127.0.0.1:8081")

      with subtest("Tunnels work over IPv6"):
          assert_page(client, "http://[::1]:8080", "from the server")

      with subtest("Tunnels come back after the server was away"):
          server.succeed("systemctl stop sshd.service")
          server.succeed("pkill -u tunnel")
          client.wait_until_fails("curl -sSf --max-time 5 http://127.0.0.1:8080", timeout=60)
          # Long enough for several attempts to reconnect to fail.
          client.sleep(10)
          server.succeed("systemctl start sshd.service")
          assert_tunnels_work()

      with subtest("A tunnel can listen on a port below 1024"):
          assert_page(client, "http://127.0.0.1:80", "from the server")
    '';
  };
}
