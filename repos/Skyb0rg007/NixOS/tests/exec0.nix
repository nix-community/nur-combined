{
  lib,
  pkgs,
  exec0,
  ...
}:
let
  tests = pkgs.runCommand "exec0-tests" { } ''
    cp -r ${exec0.src}/tests $out
    chmod -R u+w $out
    patchShebangs $out
    # The scripts run the binary from the working directory
    ln -s ${exec0}/bin/exec0 $out/exec0
  '';
in
{
  name = "exec0";
  meta = {
    timeout = 600;
    # systemd-ptybrokerd, which exec0 runs everything through, is not in 262
    broken = lib.versionOlder pkgs.systemd.version "263";
  };

  nodes.machine = {
    environment.systemPackages = [ exec0 ];

    # The tests can't answer a password prompt
    security.polkit = {
      enable = true;
      extraConfig = ''
        polkit.addRule(function(action, subject) {
          if (subject.user == "alice") {
            return polkit.Result.YES;
          }
        });
      '';
    };

    users.users = {
      alice = {
        isNormalUser = true;
        extraGroups = [ "wheel" ];
      };
      # Target of the user switching tests
      test0.isNormalUser = true;
    };
  };

  testScript = ''
    machine.wait_for_unit("multi-user.target")

    # As in upstream's meson.build, 77 means that a test was skipped
    results = {}
    for script in machine.succeed("cd ${tests} && ls tst-*.sh").split():
        status, output = machine.execute(
            f"su - alice -c 'cd ${tests} && timeout 60 ./{script}' 2>&1"
        )
        print(output)
        results[script] = status

    skipped = [t for t, status in results.items() if status == 77]
    failed = [t for t, status in results.items() if status not in (0, 77)]
    print(f"{len(results)} tests, skipped: {skipped}, failed: {failed}")
    assert results, "no tests found"
    assert not failed, f"failed tests: {failed}"
  '';
}
