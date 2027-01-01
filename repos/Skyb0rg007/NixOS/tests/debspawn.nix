{ pkgs, debspawn, ... }:
let
  python = pkgs.python3.withPackages (ps: [
    (ps.toPythonModule debspawn)
    ps.pytest
  ]);
in
{
  name = "debspawn";
  meta.timeout = 300;

  nodes.machine.services.debspawn.enable = true;

  # The tests need root. test_cud.py also needs a Debian mirror.
  testScript = ''
    machine.wait_for_unit("multi-user.target")
    machine.succeed("systemctl is-active debspawn-clear-caches.timer")
    machine.succeed("systemctl start debspawn-clear-caches.service")
    machine.succeed("cp -r ${debspawn.src}/tests /root/tests")
    print(machine.succeed("cd /root && ${python}/bin/python3 -m pytest -v tests/test_utils.py 2>&1"))
  '';
}
