{
  notepad-plus-plus-raven,
  notepadppWindows,
  nixpkgsPath,
}:

{
  name = "notepad-plus-plus-raven";

  meta.timeout = 1800;

  nodes.machine =
    { pkgs, ... }:
    {
      # Import via the caller's nixpkgs path (not `pkgs.path` from the module
      # args) so runNixOSTest does not hit import/config recursion.
      imports = [
        "${nixpkgsPath}/nixos/tests/common/x11.nix"
        "${nixpkgsPath}/nixos/tests/common/user-account.nix"
      ];

      test-support.displayManager.auto.user = "alice";
      hardware.graphics.enable = true;

      environment.systemPackages = [
        notepad-plus-plus-raven
        pkgs.weston
        pkgs.xdotool
      ];

      virtualisation.memorySize = 4096;
      virtualisation.diskSize = 10240;
      virtualisation.cores = 2;
    };

  testScript = ''
    import re
    from datetime import timedelta

    machine.start()
    machine.wait_for_x()

    with subtest("Raven restages a legacy prefix and Notepad++ edits a file"):
        prefix = "/home/alice/.local/share/notepad-plus-plus-raven/prefix"
        appdir = f"{prefix}/drive_c/Program Files/Notepad++"
        machine.succeed(
            f"mkdir -p '{appdir}' && touch '{prefix}/.notepadpp-installed' "
            f"'{appdir}/notepad++.exe' && chown -R alice '{prefix}/../..' && "
            f"chmod a-w '{appdir}' '{appdir}/notepad++.exe'"
        )
        document = f"{prefix}/drive_c/raven-test.txt"
        machine.succeed(f"su - alice -c 'echo before > {document}'")
        trace = "BaseGetNamedObjectDirectory,NtCreateSection,NtMapViewOfSection,TlsGetValue2"
        machine.succeed(
            f"su - alice -c 'DISPLAY=:0 RAVEN_TRACE_API={trace} "
            r'timeout -k 5 120 notepad-plus-plus-raven -multiInst -nosession "C:\raven-test.txt"'
            "' >/tmp/npp-raven.log 2>&1 </dev/null &"
        )
        window = "xdotool search --onlyvisible --name 'raven-test[.]txt - Notepad[+][+]$'"
        try:
            machine.wait_until_succeeds(
                f'su - alice -c "DISPLAY=:0 {window}"',
                timeout=timedelta(seconds=60),
            )
            machine.succeed(
                "su - alice -c 'export DISPLAY=:0 && "
                'id=$(xdotool search --onlyvisible --name "raven-test[.]txt - Notepad[+][+]$" | head -n1) && '
                'xdotool windowactivate --sync "$id" key ctrl+a && '
                "xdotool type raven-saved && xdotool key ctrl+s'"
            )
            machine.wait_until_succeeds(
                f"grep -Fx raven-saved '{prefix}.layers'/*/drive_c/raven-test.txt",
                timeout=timedelta(seconds=20),
            )
        finally:
            startup_log = machine.succeed("cat /tmp/npp-raven.log")
            print(startup_log)
        machine.succeed(f"grep -Fx '${notepadppWindows}' '{prefix}/.notepadpp-installed'")
        machine.succeed(f"cmp '${notepadppWindows}/notepad++.exe' '{appdir}/notepad++.exe'")
        for api in ("BaseGetNamedObjectDirectory", "NtCreateSection", "NtMapViewOfSection"):
            assert re.search(rf"api {api}\([^\n]* from notepad\+\+\.exe[^\n]*\n +u=\d+ -> 0 \(error \d+\)", startup_log), api
        assert re.search(r"api TlsGetValue2\([^\n]* from notepad\+\+\.exe[^\n]*\n +u=\d+ -> [0-9a-f]+ \(error \d+\)", startup_log)
        machine.screenshot("notepad-plus-plus-raven")

    with subtest("Notepad++ maps a window on a small Wayland output"):
        runtime = "/home/alice/raven-wayland"
        machine.succeed(
            f"su - alice -c 'mkdir -m 700 {runtime} && mkdir -p {runtime}/prefix/drive_c && "
            f"echo before > {runtime}/prefix/drive_c/raven-test.txt'"
        )
        machine.succeed(
            f"su - alice -c 'XDG_RUNTIME_DIR={runtime} "
            "weston --backend=headless --renderer=pixman --width=1024 --height=640 "
            "--socket=raven-test --idle-time=0' >/tmp/raven-weston.log 2>&1 </dev/null &"
        )
        machine.wait_until_succeeds(f"test -S {runtime}/raven-test", timeout=timedelta(seconds=20))
        machine.succeed(
            f"su - alice -c 'unset DISPLAY; export XDG_RUNTIME_DIR={runtime} WAYLAND_DISPLAY=raven-test "
            f"WAYLAND_DEBUG=client RAVEN_PREFIX={runtime}/prefix; "
            r'timeout -k 5 60 notepad-plus-plus-raven -multiInst -nosession "C:\raven-test.txt" '
            f"& echo $! > {runtime}/launcher.pid; wait' "
            ">/tmp/npp-wayland.log 2>&1 </dev/null &"
        )
        try:
            machine.wait_until_succeeds(
                r"grep -E 'xdg_surface#[0-9]+\.set_window_geometry\(0, 0, 1024, 640\)' /tmp/npp-wayland.log",
                timeout=timedelta(seconds=30),
            )
            machine.wait_until_succeeds(
                r"grep -E 'set_title\(.*raven-test[.]txt - Notepad[+][+]' /tmp/npp-wayland.log",
                timeout=timedelta(seconds=15),
            )
            machine.succeed(f'kill -0 "$(cat {runtime}/launcher.pid)"')
            machine.fail("grep -F 'Wayland connection failed' /tmp/npp-wayland.log")
        finally:
            print(machine.succeed("tail -30 /tmp/npp-wayland.log"))
  '';
}
