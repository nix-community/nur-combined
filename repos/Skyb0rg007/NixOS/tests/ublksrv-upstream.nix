{ pkgs, ublksrv, ... }:
{
  name = "ublksrv-upstream";
  meta.timeout = 1800;

  nodes.machine = {
    boot.kernelModules = [ "ublk_drv" ];
    virtualisation.cores = 4;
    virtualisation.memorySize = 2048;
    virtualisation.diskSize = 8192;
    environment.systemPackages = [
      pkgs.fio
      pkgs.nbdkit
      ublksrv
    ];
  };

  # The null, loop and nbd groups are benchmarks, except for loop/014
  testScript = ''
    import re

    machine.wait_for_unit("multi-user.target")
    machine.succeed("cp -r ${ublksrv.src}/tests /root/tests && chmod -R u+w /root/tests")
    machine.succeed("mkdir /root/tmp")

    # The runner does not report failures in its exit status
    failure = re.compile(
        r"delete \S+ failed|mount/umount .*failed$|ublkb-unknown|isn't (dead|recovered|changed)"
        r"|I/O error (while|after)|expected io error, got|did not succeed|unexpectedly succeeded"
        r"|not in IO_FLUSHER|expected failure, got|ublk add failed|, expected \d+$"
        r"|test \S+ timeout|no free ublk|not found|error:"
    )
    for test in ["generic", "loop/014"]:
        with subtest(test):
            out = machine.succeed(
                f"cd /root/tests && UBLK=$(command -v ublk) bash ./run_test.sh {test} 5 /root/tmp 2>&1",
                timeout=1500,
            )
            print(out)
            assert "running " in out, "no tests ran"
            bad = [line for line in out.splitlines() if failure.search(line)]
            assert not bad, f"failures: {bad}"
  '';
}
