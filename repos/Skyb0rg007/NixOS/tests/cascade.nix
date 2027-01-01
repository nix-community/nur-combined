{
  name = "cascade";
  meta.timeout = 120;

  nodes.machine.services.cascade = {
    enable = true;
    settings.server.servers = [ "127.0.0.1:53" ];
  };

  testScript = ''
    machine.start()
    machine.wait_for_unit("cascade.service")

    with subtest("health check"):
      machine.wait_until_succeeds("cascade health")

    with subtest("zone list"):
      machine.succeed("cascade zone list")
  '';
}
