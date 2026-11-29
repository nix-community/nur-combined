{
  lib,
  testers,
  mdatp,
}:

testers.runNixOSTest {
  name = "mdatp";

  meta.maintainers = with lib.maintainers; [ codgician ];

  nodes.machine = {
    environment.systemPackages = [ mdatp ];
  };

  testScript = ''
    start_all()
    machine.wait_for_unit("multi-user.target")

    # Verify the wrapped CLI runs inside the FHS sandbox without a daemon and
    # reads bundled resources under /opt/microsoft/mdatp.
    notice = machine.succeed("mdatp notice")
    assert "THIRD PARTY SOFTWARE NOTICES" in notice

    # Verify bundled binaries resolve all dynamic dependencies inside the FHS
    # environment and that NixOS-specific FHS paths (/bin/bash, libpam uprobe
    # target, /boot/config-$(uname -r)) are present.
    machine.succeed(
      "${mdatp}/libexec/mdatp/fhs bash -euo pipefail -c '"
      "test -x /bin/bash; "
      "test -e /usr/lib64/libpam.so.0; "
      "test -r \"/boot/config-$(uname -r)\"; "
      "for bin in /opt/microsoft/mdatp/sbin/*; do "
      "  missing=$(LD_LIBRARY_PATH=/opt/microsoft/mdatp/lib ldd \"$bin\" | grep \"not found\" || true); "
      "  if [[ -n \"$missing\" ]]; then echo \"$bin: $missing\" >&2; exit 1; fi; "
      "done'"
    )

    # Exercise install_helper inside the FHS environment (verifies bundled
    # Boost/libc++ runtime and JSON state read/write).
    out = machine.succeed(
      "${mdatp}/libexec/mdatp/fhs bash -euo pipefail -c '"
      "d=$(mktemp -d); trap \"rm -rf $d\" EXIT; f=\"$d/state.json\"; "
      "/opt/microsoft/mdatp/sbin/install_helper set-json --file \"$f\" --field releaseRing --type string --value Production; "
      "/opt/microsoft/mdatp/sbin/install_helper get-json --file \"$f\" --field releaseRing'"
    )
    assert out.strip() == "Production", f"Unexpected install_helper output: {out!r}"

    # Verify shell completions are installed.
    machine.succeed("test -f ${mdatp}/share/bash-completion/completions/mdatp.bash")
    machine.succeed("test -f ${mdatp}/share/zsh/site-functions/_mdatp")
  '';
}
