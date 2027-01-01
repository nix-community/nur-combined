{
  life-115-bin-nixpak,
  nixpkgsPath,
}:

let
  mainProgram = life-115-bin-nixpak.meta.mainProgram or "115-life";
in
{
  name = "life-115-bin-nixpak";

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
        life-115-bin-nixpak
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

    with subtest("Unsandboxed dot-wrapper is not exposed in nixpak bin"):
        machine.fail("test -e ${life-115-bin-nixpak}/bin/.115-life-wrapped")

    with subtest("115-life-nixpak launches under X11 and isolates $HOME"):
        machine.succeed(
            "su - alice -c 'mkdir -p ~/.ssh && echo secret > ~/.ssh/id_test'"
        )
        machine.succeed(
            "su - alice -c 'XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus DISPLAY=:0 nohup ${mainProgram} >/tmp/115-life-nixpak.log 2>&1 &'"
        )
        machine.wait_until_succeeds(
            "pgrep -u alice -f '/opt/115life/Life115' >/dev/null",
            timeout=60,
        )
        pid = machine.succeed(
            "pgrep -u alice -n -f '/opt/115life/Life115'"
        ).strip()
        machine.fail(f"test -e /proc/{pid}/root/home/alice/.ssh/id_test")
        machine.succeed(f"test -d /proc/{pid}/root/home/alice/Downloads")

        machine.execute(
            "su - alice -c '"
            "for i in $(seq 1 20); do "
            "DISPLAY=:0 xwininfo -root -tree | grep -qiE \"115|life\" && exit 0; "
            "sleep 1; done; exit 0'"
        )
        machine.screenshot("life-115-bin-nixpak")
        machine.succeed(
            "! grep -q 'error while loading shared libraries' /tmp/115-life-nixpak.log; "
            "! grep -q 'System.DllNotFoundException' /tmp/115-life-nixpak.log; "
            "! grep -q 'XOpenDisplay failed' /tmp/115-life-nixpak.log"
        )
        machine.execute("pkill -u alice -f '/opt/115life/Life115' || true")
  '';
}
