{
  life-115-bin,
  nixpkgsPath,
}:

let
  mainProgram = life-115-bin.meta.mainProgram or "115-life";
in
{
  name = "life-115-bin";

  meta.timeout = 600;

  nodes.machine =
    { pkgs, ... }:
    {
      imports = [
        "${nixpkgsPath}/nixos/tests/common/x11.nix"
        "${nixpkgsPath}/nixos/tests/common/user-account.nix"
      ];

      test-support.displayManager.auto.user = "alice";
      hardware.graphics.enable = true;

      environment.systemPackages = [
        life-115-bin
        pkgs.xwininfo
        pkgs.procps
      ];

      users.users.alice.extraGroups = [
        "video"
        "render"
      ];

      virtualisation.memorySize = 4096;
      virtualisation.cores = 2;
    };

  testScript = ''
    machine.start()
    machine.wait_for_x()

    with subtest("115-life launches under X11 from arbitrary working directory"):
        machine.succeed(
            "su - alice -c 'cd /tmp && XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus DISPLAY=:0 setsid -f ${mainProgram} </dev/null >/tmp/115-life.log 2>&1'"
        )
        try:
            machine.wait_until_succeeds(
                "pgrep -u alice -f '/opt/115life/Life115' >/dev/null",
                timeout=60,
            )
        except Exception:
            print(machine.execute("cat /tmp/115-life.log || true")[1])
            raise
        machine.execute(
            "su - alice -c '"
            "for i in $(seq 1 20); do "
            "DISPLAY=:0 xwininfo -root -tree | grep -qiE \"115|life\" && exit 0; "
            "sleep 1; done; exit 0'"
        )
        machine.screenshot("life-115-bin")
        machine.succeed(
            "! grep -q 'error while loading shared libraries' /tmp/115-life.log; "
            "! grep -q 'System.DllNotFoundException' /tmp/115-life.log; "
            "! grep -q 'XOpenDisplay failed' /tmp/115-life.log"
        )
        machine.execute("pkill -u alice -f '/opt/115life/Life115' || true")
  '';
}
