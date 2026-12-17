{
  pkgs,
  testers,
  cheip-shell,
}:

let
  user = "alice";
  uid = 1000;
  sessionEnv = "XDG_RUNTIME_DIR=/run/user/${toString uid} DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/${toString uid}/bus";
in
testers.runNixOSTest {
  name = "cheip-os";

  nodes.machine = {
    imports = [ ../../../modules/cheip.nix ];

    users.users.${user} = {
      isNormalUser = true;
      description = "Alice Foobar";
      password = "foobar";
      uid = uid;
      extraGroups = [ "wheel" ];
    };

    services.desktopManager.cheip = {
      enable = true;
      package = cheip-shell;
    };

    services.displayManager = {
      sddm.enable = true;
      sddm.wayland.enable = true;
      defaultSession = "cheip";
      autoLogin.enable = true;
      autoLogin.user = user;
    };

    # Provide a DRM/KMS device and an absolute pointer for linuxkms.
    virtualisation.qemu.options = [
      "-vga none"
      "-device virtio-gpu-pci"
      "-device virtio-tablet-pci"
    ];
    virtualisation.memorySize = 3072;
    virtualisation.cores = 2;

    environment.systemPackages = [
      pkgs.glib
      pkgs.wayland-utils
    ];
  };

  testScript = ''
    import shlex

    def user(command):
        return "su - " + "${user}" + " -c " + shlex.quote("export ${sessionEnv}; " + command)

    def diagnostics():
        for command in [
            "journalctl -b --no-pager -o cat | tail -250",
            "journalctl -b --no-pager -o cat | grep -iE 'cheip|slint|libseat|drm|egl|kms|wayland|session' | tail -120",
            "ls -la /run/user/${toString uid} || true",
            "coredumpctl --no-pager || true",
            user("systemctl --user status graphical-session.target --no-pager || true"),
        ]:
            status, output = machine.execute(command)
            print(f"Diagnostic (status {status}): {command}\n{output}")

    try:
        start_all()
        machine.wait_for_unit("display-manager.service")

        with subtest("Cheip OS session is registered with the display manager"):
            machine.succeed("test -x /run/current-system/sw/bin/cheip-session")
            machine.succeed("test -x /run/current-system/sw/bin/cheip-shell")
            machine.succeed("test -x /run/current-system/sw/bin/cheip-web")
            machine.succeed("grep -q '^DesktopNames=cheip$' /run/current-system/sw/share/wayland-sessions/cheip.desktop")
            machine.succeed("grep -q '^Exec=/nix/store/' /run/current-system/sw/share/wayland-sessions/cheip.desktop")

        with subtest("SDDM autologin starts cheip-shell on DRM/KMS"):
            machine.wait_until_succeeds("pgrep -f '[b]in/.*cheip-shell'", timeout=120)

        with subtest("logind records a Wayland user session"):
            sid = machine.succeed("loginctl list-sessions --no-legend | awk '/${user}/ {print $1; exit}'").strip()
            machine.succeed(f"loginctl show-session {sid} -p Type | grep -q '^Type=wayland$'")
            machine.succeed(f"loginctl show-session {sid} -p Class | grep -q '^Class=user$'")

        with subtest("The session environment and graphical-session.target are active"):
            shell_pid = machine.succeed("pgrep -f '[b]in/.*cheip-shell' | head -n 1").strip()
            environ = f"xargs --null --max-args=1 echo < /proc/{shell_pid}/environ"
            machine.succeed(f"{environ} | grep -x 'XDG_CURRENT_DESKTOP=cheip'")
            machine.succeed(f"{environ} | grep -x 'XDG_SESSION_DESKTOP=cheip'")
            machine.succeed(f"{environ} | grep -x 'XDG_SESSION_TYPE=wayland'")
            machine.wait_until_succeeds(
                user("systemctl --user is-active graphical-session.target"), timeout=30
            )
            machine.succeed(user(
                "export WAYLAND_DISPLAY=$(systemctl --user show-environment "
                "| sed -n 's/^WAYLAND_DISPLAY=//p'); "
                'test -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" && '
                "wayland-info | grep -F wl_compositor"
            ))

        with subtest("Portal backend and companion tools are wired"):
            machine.succeed("test -f /run/current-system/sw/share/xdg-desktop-portal/portals/cheip.portal")
            machine.succeed("test -f /run/current-system/sw/share/xdg-desktop-portal/cheip-portals.conf")
            machine.succeed("grep -q '^Exec=/nix/store/' /run/current-system/sw/share/dbus-1/services/org.freedesktop.impl.portal.desktop.cheip.service")

        with subtest("Nothing in the session has coredumped"):
            machine.fail("coredumpctl --json=short | grep -Ei 'cheip|slint'")

        machine.sleep(5)
        machine.screenshot("cheip-os")
    except Exception:
        diagnostics()
        raise
  '';
}
