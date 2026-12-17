{ lib, self, ... }:

let
  port = 8000;
in
{
  name = "rustypaste";

  nodes.server = { pkgs, ... }: {
    imports = [ self.nixosModules.rustypaste ];
    services.rustypaste = {
      enable = true;
      openFirewall = true;
      settings.server.address = "127.0.0.1:${toString port}";
    };
    environment.systemPackages = [ pkgs.curl ];
  };

  testScript = ''
    start_all()
    with subtest("start rustypaste"):
        server.wait_for_unit("rustypaste.service")
        server.wait_for_open_port(${toString port})

    with subtest("upload and retrieve a file"):
        server.succeed("echo 'hello world' > /tmp/hello.txt")
        url = server.succeed(
            "curl --fail -s -F 'file=@/tmp/hello.txt' http://localhost:${toString port}"
        ).strip()
        assert server.succeed(f"curl --fail -s '{url}'").strip() == "hello world"

    with subtest("respect the maximum content length"):
        server.succeed("head -c 11534336 /dev/zero > /tmp/big.txt")
        server.fail("curl --fail -s -F 'file=@/tmp/big.txt' http://localhost:${toString port}")
  '';

  meta.maintainers = with lib.maintainers; [
    bartoostveen
  ];
}
