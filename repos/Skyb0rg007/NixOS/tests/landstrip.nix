{ landstrip, ... }:
let
  # The test runner is part of the binary
  selftest = landstrip.overrideAttrs (prevAttrs: {
    pname = "landstrip-selftest";
    postPatch = (prevAttrs.postPatch or "") + ''
      substituteInPlace Makefile \
        --replace-fail "build --release" "build --release --features selftest"
      # The policies under test only allow the FHS system directories
      substituteInPlace src/selftest/state.rs \
        --replace-fail 'for sys in ["/usr",' 'for sys in ["/nix/store", "/usr",'
      substituteInPlace src/selftest/fs_policy.rs \
        --replace-fail '"/usr", "/lib", "/lib64",' '"/nix/store", "/usr", "/lib", "/lib64",'
    '';
  });
in
{
  name = "landstrip";
  meta.timeout = 1200;

  nodes.machine =
    { pkgs, ... }:
    {
      virtualisation.cores = 4;
      # landstrip reads xattrs of the programs that it runs, which fails on the
      # shared store
      virtualisation.useNixStoreImage = true;
      virtualisation.memorySize = 2048;
      environment.systemPackages = [
        selftest
        # For the D-Bus proxy test, which is skipped without them
        pkgs.dbus
        pkgs.glib
        pkgs.xdg-dbus-proxy
      ];
      systemd.tmpfiles.rules = [
        "L+ /bin/cat - - - - ${pkgs.coreutils}/bin/cat"
        "L+ /bin/true - - - - ${pkgs.coreutils}/bin/true"
      ];
      users.users.alice.isNormalUser = true;
    };

  # Only the container shield, since the machine shield needs KVM
  testScript = ''
    machine.wait_for_unit("multi-user.target")
    print(machine.succeed("su - alice -c 'landstrip selftest --shield container' 2>&1"))
  '';
}
