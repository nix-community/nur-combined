{
  lib,
  self,
  ...
}:

let
  port = 12345;
  dnsmasqPort = 12346;
in
{
  name = "dns-exporter";

  nodes.server = { pkgs, ... }: {
    imports = [ self.nixosModules.dns-exporter ];

    services.dns-exporter = {
      enable = true;
      inherit port;
      settings.modules.example = {
        protocol = "udp";
        server = "127.0.0.1:${toString dnsmasqPort}";
        query_name = "example.com";
        query_type = "A";
        family = "ipv4";
        timeout = 2;
      };
    };

    services.dnsmasq = {
      enable = true;
      settings = {
        port = dnsmasqPort;
        listen-address = "127.0.0.1";
        bind-interfaces = true;
        address = "/example.com/192.0.2.1";
      };
    };

    environment.systemPackages = [ pkgs.curl ];
  };

  testScript = ''
    start_all()
    with subtest("start dns-exporter"):
        server.wait_for_unit("dnsmasq.service")
        server.wait_for_unit("dns-exporter.service")
        server.wait_for_open_port(${toString port})
        server.succeed("curl --fail --silent http://localhost:${toString port}/metrics")

    with subtest("load configured module"):
        config = server.succeed("curl --fail --silent 'http://localhost:${toString port}/config?module=example'")
        assert '"query_name": "example.com"' in config
        assert '"query_type": "A"' in config

    with subtest("query DNS server"):
        metrics = server.succeed("curl --fail --silent 'http://localhost:${toString port}/query?module=example'")
        assert any(
            line.startswith("dnsexp_dns_query_success") and line.endswith(" 1.0")
            for line in metrics.splitlines()
        )
  '';

  meta.maintainers = with lib.maintainers; [
    bartoostveen
  ];
}
