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
        pkgs.xwininfo
      ];

      virtualisation.memorySize = 4096;
      virtualisation.diskSize = 10240;
      virtualisation.cores = 2;
    };

  testScript = ''
    from datetime import timedelta

    machine.start()
    machine.wait_for_x()

    with subtest("Raven restages a legacy prefix and starts the source-built executable under X11"):
        prefix = "/home/alice/.local/share/notepad-plus-plus-raven/prefix"
        appdir = f"{prefix}/drive_c/Program Files/Notepad++"
        machine.succeed(
            f"mkdir -p '{appdir}' && touch '{prefix}/.notepadpp-installed' "
            f"'{appdir}/notepad++.exe' && chown -R alice '{prefix}/../..' && "
            f"chmod a-w '{appdir}' '{appdir}/notepad++.exe'"
        )
        # Trace command-line initialization in the guest CRT so the test
        # distinguishes entering the PE from copying it into the prefix.
        machine.succeed(
            "su - alice -c 'DISPLAY=:0 RAVEN_TRACE_API=GetCommandLineW "
            "timeout -k 5 30 notepad-plus-plus-raven' "
            ">/tmp/npp-raven.log 2>&1 || true",
            timeout=timedelta(minutes=5),
        )
        print(machine.succeed("cat /tmp/npp-raven.log || true"))
        machine.succeed(f"grep -Fx '${notepadppWindows}' '{prefix}/.notepadpp-installed'")
        machine.succeed(f"cmp '${notepadppWindows}/notepad++.exe' '{appdir}/notepad++.exe'")
        machine.succeed(
            "grep -F 'api GetCommandLineW(' /tmp/npp-raven.log"
        )
        machine.screenshot("notepad-plus-plus-raven")
  '';
}
