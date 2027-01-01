{ pkgs, libpathrs, ... }:
let
  testArchive =
    extraFeatures:
    pkgs.callPackage ../pkgs/by-name/libpathrs/test-archive.nix { inherit libpathrs extraFeatures; };

  # The racing tests disturb the others, so upstream runs them separately too
  run =
    archive:
    pkgs.writeShellScript "libpathrs-tests" ''
      set -euo pipefail
      export HOME=$(mktemp -d)
      cd "$HOME"
      cp -r ${libpathrs.src} src
      chmod -R u+w src
      ulimit -n "$(ulimit -Hn)"
      ${pkgs.cargo-nextest}/bin/cargo-nextest nextest run \
        --archive-file ${archive}/tests.tar.zst \
        --workspace-remap "$HOME/src" \
        --no-fail-fast --status-level fail --final-status-level fail \
        -E 'not test(#tests::test_race_*)'
    '';
in
{
  name = "libpathrs";
  meta.timeout = 1800;

  nodes.machine = {
    virtualisation.cores = 4;
    virtualisation.memorySize = 2048;
    virtualisation.diskSize = 4096;
    users.users.alice.isNormalUser = true;
  };

  testScript = ''
    machine.wait_for_unit("multi-user.target")

    with subtest("unprivileged"):
        print(machine.succeed("su - alice -c ${run (testArchive [ ])} 2>&1"))

    with subtest("root"):
        print(machine.succeed("${
          run (testArchive [
            "_test_as_root"
            "_test_can_mknod"
          ])
        } 2>&1"))
  '';
}
