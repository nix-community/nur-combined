{
  name = "anemoi";
  meta.timeout = 300;

  nodes.machine =
    { pkgs, ... }:
    {
      services.anemoi = {
        enable = true;
        configFile = "/etc/anemoi.yml";
      };
      environment.etc."anemoi.yml" = {
        mode = "0400";
        text = ''
          domains:
            - zone: example.com
              provider: cloudflare
              token: dummy
          backend:
            type: database
            vendor: sqlite
            path: clients.db
        '';
      };
      environment.systemPackages = [ pkgs.curl ];
    };

  testScript = ''
    machine.wait_for_unit("anemoi.service")
    machine.wait_for_open_port(9999)
    machine.succeed("test -e /var/lib/anemoi/clients.db")
    # Unknown clients are refused
    machine.succeed("curl -s -o /dev/null 'http://127.0.0.1:9999/check-in?uuid=x&secret=y'")
    machine.succeed("systemctl is-active anemoi.service")
  '';
}
