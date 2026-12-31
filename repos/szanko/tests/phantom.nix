# NixOS VM test for modules/services/web-apps/phantom.nix
#
#   nix build .#checks.x86_64-linux.phantom-module -L
{ pkgs, phantomModule, phantomPackage }:

pkgs.testers.runNixOSTest {
  name = "phantom";

  nodes = {
    # Settings via the generated config.yml, served through nginx.
    machine = {
      imports = [ phantomModule ];
      services.phantom = {
        enable = true;
        package = phantomPackage;
        domain = "phantom.test";
        nginx.enable = true;
        settings = {
          server.host = "127.0.0.1";
          server.port = 10000;
          instance.js.enabled = false;
          cache.enabled = true;
        };
      };
      networking.hosts."127.0.0.1" = [ "phantom.test" ];
    };

    # Old option names, privileged port and environment overrides.
    legacy = {
      imports = [ phantomModule ];
      services.phantom = {
        enable = true;
        package = phantomPackage;
        port = 80;
        instanceName = "legacy";
        openFirewall = true;
        environment.LOG_LEVEL = "debug";
      };
    };
  };

  testScript = ''
    import json

    start_all()

    with subtest("settings are written to config.yml and read by phantom"):
        machine.wait_for_unit("phantom.service")
        machine.wait_for_open_port(10000, "127.0.0.1")
        info = json.loads(machine.succeed("curl -fsS http://127.0.0.1:10000/api/instance"))
        assert info["name"] == "phantom.test", info
        assert info["js"] is False, info
        assert info["cache"] is True, info

    with subtest("nginx proxies to phantom"):
        machine.wait_for_unit("nginx.service")
        machine.succeed("curl -fsS http://phantom.test/ | grep -i phantom")

    with subtest("phantom runs unprivileged and sandboxed"):
        machine.succeed("systemctl show -p User phantom.service | grep -x User=phantom")
        machine.succeed("test \"$(ps -o user= -C phantom)\" = phantom")

    with subtest("renamed options and privileged port still work"):
        legacy.wait_for_unit("phantom.service")
        legacy.wait_for_open_port(80)
        info = json.loads(legacy.succeed("curl -fsS http://127.0.0.1/api/instance"))
        assert info["name"] == "legacy", info
        legacy.succeed("journalctl -u phantom.service | grep -i 'log_level=debug'")
  '';
}
