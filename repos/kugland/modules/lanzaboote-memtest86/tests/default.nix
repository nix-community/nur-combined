{ pkgs, inputs }:
let
  inherit (pkgs) lib;

  # Without lanzaboote, nixpkgs installs Memtest86+, and there may be no keys.
  installsWith =
    extra:
    (pkgs.nixos [
      ../.
      {
        boot.loader.systemd-boot = {
          enable = true;
          memtest86.enable = true;
        };
        system.stateVersion = lib.trivial.release;
      }
      extra
    ]).config.systemd.services
      ? install-memtest86;

  failures = lib.runTests {
    testLanzabooteNotImported = {
      expr = installsWith { };
      expected = false;
    };
    testLanzabooteDisabled = {
      expr = installsWith { imports = [ inputs.lanzaboote.nixosModules.lanzaboote ]; };
      expected = false;
    };
  };

  keys = pkgs.runCommand "test-keys" { nativeBuildInputs = [ pkgs.openssl ]; } ''
    for name in one two; do
      mkdir -p $out/$name
      openssl req -new -x509 -newkey rsa:2048 -nodes -subj "/CN=$name/" -days 3650 \
        -keyout $out/$name/db.key -out $out/$name/db.pem
    done
  '';
in
{
  lanzaboote-memtest86-module =
    if failures == [ ] then
      pkgs.runCommand "lanzaboote-memtest86-module-check" { } "touch $out"
    else
      throw "failed tests: ${lib.generators.toPretty { } failures}";

  lanzaboote-memtest86 = pkgs.testers.runNixOSTest {
    name = "lanzaboote-memtest86";

    nodes.machine = {
      imports = [
        ../.
        inputs.lanzaboote.nixosModules.lanzaboote
      ];
      boot = {
        lanzaboote = {
          enable = true;
          pkiBundle = "/var/lib/sbctl";
          # The VM boots its kernel directly, so this never runs.
          package = pkgs.writeShellScriptBin "lzbt" "exit 1";
        };
        loader.systemd-boot.memtest86 = {
          enable = true;
          sortKey = "zz-test";
        };
      };
      virtualisation = {
        emptyDiskImages = [ 64 ];
        fileSystems."/boot" = {
          device = "/dev/vdb";
          fsType = "vfat";
          autoFormat = true;
        };
      };
      system.activationScripts.testKeys = ''
        mkdir -p /var/lib/sbctl/keys
        [ -e /var/lib/sbctl/keys/db ] || cp -r ${keys}/one /var/lib/sbctl/keys/db
      '';
      environment.systemPackages = [ pkgs.sbsigntool ];
    };

    testScript = ''
      import json

      image = "/boot/EFI/memtest86plus/memtest86plus.efi"

      def verify(key):
          return f"sbverify --cert ${keys}/{key}/db.pem {image}"

      def reinstall():
          machine.succeed("systemctl restart install-memtest86.service")

      machine.wait_for_unit("multi-user.target")
      machine.succeed("mountpoint /boot")

      with subtest("the image is signed with lanzaboote's key"):
          machine.succeed(verify("one"))

      with subtest("systemd-boot would list it"):
          entries = json.loads(
              machine.succeed("SYSTEMD_RELAX_ESP_CHECKS=1 bootctl --esp-path=/boot list --json=short")
          )
          entry = next(e for e in entries if e.get("id") == "memtest86plus.conf")
          assert entry["sortKey"] == "zz-test", entry
          machine.succeed(f"test /boot{entry['efi']} -ef {image}")

      with subtest("an intact image is not written again"):
          before = machine.succeed(f"stat -c '%i %y' {image}")
          machine.succeed("sleep 3")
          reinstall()
          assert machine.succeed(f"stat -c '%i %y' {image}") == before

      with subtest("a corrupt image is repaired"):
          machine.succeed(f"printf XXXXXXXX | dd of={image} bs=1 seek=20000 conv=notrunc")
          machine.fail(verify("one"))
          reinstall()
          machine.succeed(verify("one"))

      with subtest("a new key replaces the signature"):
          machine.succeed("cp -r ${keys}/two/. /var/lib/sbctl/keys/db/")
          reinstall()
          machine.succeed(verify("two"))
          machine.fail(verify("one"))
    '';
  };
}
