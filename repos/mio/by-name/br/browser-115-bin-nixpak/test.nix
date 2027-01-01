{
  browser-115-bin-nixpak,
  nixpkgsPath,
}:

let
  mainProgram = browser-115-bin-nixpak.meta.mainProgram or "115-browser";
in
{
  name = "browser-115-bin-nixpak";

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
        browser-115-bin-nixpak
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

    with subtest("115-browser-nixpak prints version"):
        version_out = machine.succeed(
            "su - alice -c 'XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus ${mainProgram} --version'"
        )
        assert "115Browser" in version_out, f"Unexpected version output: {version_out}"

    with subtest("115-browser-nixpak launches under X11 and isolates $HOME"):
        machine.succeed(
            "su - alice -c 'mkdir -p ~/.ssh && echo secret > ~/.ssh/id_test'"
        )
        machine.succeed(
            "su - alice -c 'XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus DISPLAY=:0 nohup ${mainProgram} >/tmp/115-browser-nixpak.log 2>&1 &'"
        )
        machine.wait_until_succeeds(
            "pgrep -u alice -f '/opt/115/115Browser/115Browser' >/dev/null",
            timeout=60,
        )
        pid = machine.succeed(
            "pgrep -u alice -n -f '/opt/115/115Browser/115Browser'"
        ).strip()
        machine.fail(f"test -e /proc/{pid}/root/home/alice/.ssh/id_test")
        machine.succeed(f"test -d /proc/{pid}/root/home/alice/Downloads")
        machine.succeed(f"test -d /proc/{pid}/root/home/alice/.config/115Browser")

        machine.execute(
            "su - alice -c '"
            "for i in $(seq 1 20); do "
            "DISPLAY=:0 xwininfo -root -tree | grep -qiE \"115|browser|chromium\" && exit 0; "
            "sleep 1; done; exit 0'"
        )
        machine.screenshot("browser-115-bin-nixpak")
        machine.succeed(
            "! grep -q 'error while loading shared libraries' /tmp/115-browser-nixpak.log"
        )
        machine.execute("pkill -u alice -f '/opt/115/115Browser/115Browser' || true")
  '';
}
