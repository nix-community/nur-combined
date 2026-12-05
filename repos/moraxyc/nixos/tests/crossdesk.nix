{
  pkgs,
  ...
}:

pkgs.testers.runNixOSTest {
  name = "crossdesk";

  nodes.machine = {
    imports = [ ../modules/programs/crossdesk.nix ];

    virtualisation.memorySize = 2048;

    users.users.alice.isNormalUser = true;

    programs.crossdesk = {
      enable = true;
      package = pkgs.crossdesk;
      autoStart = true;
      openFirewall = true;
      uinput.users = [ "alice" ];
      headless = {
        enable = true;
        user = "alice";
      };
    };
  };

  testScript = ''
    machine.wait_for_unit("multi-user.target")

    with subtest("headless virtual desktop starts at boot"):
        machine.wait_for_unit("crossdesk-headless.service", "alice")
        machine.wait_until_succeeds("pgrep -u alice -x Xvfb")
        pid = machine.wait_until_succeeds("pgrep -u alice -x -n crossdesk").strip()
        machine.succeed(
            f"tr '\\0' '\\n' < /proc/{pid}/environ | grep -qx MINIRTC_DIRECT_UDP_PORT_RANGE=47570-47601"
        )

    with subtest("autostart entry passes --autostart"):
        machine.succeed(
            "grep -qE '^Exec=crossdesk +--autostart$' /run/current-system/sw/etc/xdg/autostart/crossdesk.desktop"
        )
        machine.succeed(
            "grep -qx 'Environment=\"MINIRTC_DIRECT_UDP_PORT_RANGE=47570-47601\"' /etc/systemd/user/app-crossdesk@autostart.service.d/overrides.conf"
        )

    with subtest("firewall opens direct connection ports"):
        machine.succeed("iptables -S nixos-fw | grep -q -- '--dport 52888'")
        machine.succeed("iptables -S nixos-fw | grep -q -- '--dport 47570:47601'")

    with subtest("uinput is writable for listed users"):
        machine.succeed("id -nG alice | grep -qw uinput")
        machine.succeed("stat -c %G /dev/uinput | grep -qx uinput")

    with subtest("service stays up"):
        machine.sleep(10)
        machine.wait_for_unit("crossdesk-headless.service", "alice")
  '';
}
