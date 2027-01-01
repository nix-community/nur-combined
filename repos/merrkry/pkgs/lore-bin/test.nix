lore:
{ pkgs, ... }:

let
  domain = "server.test";
in
{
  name = "loreserver";

  nodes = {
    acme = {
      imports = [ "${pkgs.path}/nixos/tests/common/acme/server" ];
    };

    server = {
      imports = [
        "${pkgs.path}/nixos/tests/common/acme/client"
        ../../modules/nixos/loreserver.nix
      ];

      networking.domain = "test";
      networking.firewall.allowedTCPPorts = [ 80 ];
      security.acme.certs.${domain}.listenHTTP = ":80";

      services.loreserver = {
        enable = true;
        package = lore;
        openFirewall = true;
        useACMEHost = domain;
      };

      environment.systemPackages = [ pkgs.curl ];
      virtualisation.memorySize = 2048;
    };

    client =
      { nodes, ... }:
      {
        environment.systemPackages = [
          lore
          pkgs.curl
          pkgs.openssl
        ];
        # Trusts the CA's management endpoint, which serves the root of the certificates it issues.
        security.pki.certificateFiles = [ nodes.acme.test-support.acme.caCert ];
      };
  };

  testScript = ''
    def wait_for_health():
        server.wait_until_succeeds("curl -fsS http://127.0.0.1:41339/health_check", timeout=60)

    # Trusts only the certificates the ACME CA issues, not the placeholder the server starts with.
    lore = "SSL_CERT_FILE=/root/acme-root.pem lore"

    def clone_and_check(name):
        client.succeed(f"{lore} clone lores://${domain}:41337/project /root/{name}")
        client.succeed(f"grep -qx 'Hello, Lore' /root/{name}/hello.txt")
        client.succeed(f"cmp /root/project/sample.bin /root/{name}/sample.bin")

    start_all()
    acme.wait_for_unit("pebble.service")
    client.wait_until_succeeds("curl -fsS https://acme.test:15000/roots/0 > /root/acme-root.pem")

    with subtest("the server restarts with the issued certificate"):
        client.wait_until_succeeds(
            "openssl s_client -connect ${domain}:41337 -verify_return_error "
            "-CAfile /root/acme-root.pem < /dev/null",
            timeout=120,
        )
        wait_for_health()

    with subtest("push to and clone from the server over verified TLS"):
        client.succeed("mkdir /root/project")
        client.succeed(f"cd /root/project && {lore} repository create lores://${domain}:41337/project")
        client.succeed("echo 'Hello, Lore' > /root/project/hello.txt")
        client.succeed("head -c 65536 /dev/urandom > /root/project/sample.bin")
        client.succeed(f"cd /root/project && {lore} stage hello.txt sample.bin")
        client.succeed(f"cd /root/project && {lore} commit 'Initial revision'")
        client.succeed(f"cd /root/project && {lore} push")
        clone_and_check("clone")

    with subtest("repositories survive a server restart"):
        server.systemctl("restart loreserver.service")
        wait_for_health()
        clone_and_check("clone-after-restart")
  '';
}
