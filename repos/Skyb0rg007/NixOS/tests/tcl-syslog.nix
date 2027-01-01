{
  pkgs,
  tcl9Packages,
  tcl-syslog,
  ...
}:
let
  tests = pkgs.runCommand "tcl-syslog-tests" { } ''
    cp -r ${tcl-syslog.src} $out
    chmod -R u+w $out
    # Where a build in the source tree would put the library
    ln -s $(find ${tcl-syslog}/lib -name '*.so') $out/
    echo 'package ifneeded harness 1.0 "[list source [file join $dir harness.tcl]]; package provide harness 1.0"' \
      > $out/tests/pkgIndex.tcl
  '';
in
{
  name = "tcl-syslog";
  meta.timeout = 300;

  nodes.machine = {
    # The tests watch /var/log/syslog
    services.rsyslogd = {
      enable = true;
      defaultConfig = "*.* /var/log/syslog";
    };
  };

  testScript = ''
    machine.wait_for_unit("syslog.service")
    machine.succeed("logger hello")
    machine.wait_until_succeeds("grep -q hello /var/log/syslog")
    out = machine.succeed(
        "cd ${tests}/tests && TCLLIBPATH='${tcl9Packages.tcllib}/lib ${tests}/tests' "
        "${pkgs.tcl-9_0}/bin/tclsh9.0 runtests.tcl 2>&1"
    )
    print(out)
    # Tests are skipped if the log can't be watched
    assert "Passed\t3\tSkipped\t0\tFailed\t0" in out, "not all tests passed"
  '';
}
