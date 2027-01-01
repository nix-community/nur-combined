{
  name = "tpm2cd";
  meta.timeout = 600;

  nodes.machine =
    { lib, pkgs, ... }:
    {
      virtualisation.tpm.enable = true;

      services.tpm2cd = {
        enable = true;
        user = "alice";
        # Provisioned by the test script, so not known at build time.
        certificate = "/etc/tpm2cd/card.pgp";
        keys.sign = "/etc/tpm2cd/sign.tpm";
      };
      # Started once the keys exist.
      systemd.services.tpm2cd.wantedBy = lib.mkForce [ ];

      specialisation.bob.configuration.services.tpm2cd.user = lib.mkForce "bob";

      environment.systemPackages = [
        pkgs.expect
        pkgs.gnupg
        pkgs.iproute2
        pkgs.tpm2-tools
      ];

      users.users.alice.isNormalUser = true;
      users.users.bob.isNormalUser = true;
    };

  testScript = ''
    import re

    PIN = "correct-horse"
    # Hexadecimal, as tpm2sh pin prompts for it
    OWNER_AUTH = "6f776e6572"

    machine.wait_for_unit("multi-user.target")
    machine.wait_until_succeeds("test -c /dev/tpmrm0")

    def as_user(user, cmd):
        return f"su - {user} -c {cmd!r}"

    with subtest("provision a signing subkey"):
        machine.succeed(f"tpm2_changeauth -T device:/dev/tpmrm0 -c owner hex:{OWNER_AUTH}")

        gpg = "GNUPGHOME=/root/offline gpg --batch --pinentry-mode loopback --passphrase '''"
        machine.succeed("mkdir -m 700 /root/offline /etc/tpm2cd")
        machine.succeed(f"{gpg} --quick-generate-key 'Test <test@example.org>' nistp256 cert never")
        listing = machine.succeed(f"{gpg} --with-colons --list-keys")
        primary = re.findall(r"^fpr:+([0-9A-F]{40}):", listing, re.M)[0]
        machine.succeed(f"{gpg} --quick-add-key {primary} nistp256 sign never")
        listing = machine.succeed(f"{gpg} --with-colons --list-keys --with-subkey-fingerprint")
        subkey = re.findall(r"^fpr:+([0-9A-F]{40}):", listing, re.M)[1]
        machine.succeed(f"{gpg} --export > /etc/tpm2cd/card.pgp")
        machine.succeed(f"{gpg} --export-secret-subkeys > /root/subkeys.pgp")

        auth = f"-A 'owner:hmac:hex=echo {OWNER_AUTH}'"
        # /dev/tpmrm0 drops transient objects between commands.
        vtpm = "--vtpm /root/vtpm"
        handle = machine.succeed(
            f"tpm2sh {vtpm} {auth} create-primary --no-password ecc-nist-p256:sha256"
        ).strip()
        machine.succeed(f"tpm2sh {vtpm} {auth} evict {handle} 81000001")
        machine.succeed(
            "expect -c '"
            "set timeout 30; "
            f"spawn tpm2sh -A \"owner:hmac:hex=echo {OWNER_AUTH}\" pin 81000001 01500041; "
            f"expect \"New PIN: \"; send \"{PIN}\\r\"; "
            f"expect \"Confirm new PIN: \"; send \"{PIN}\\r\"; "
            "expect eof; exit [lindex [wait] 3]'"
        )
        machine.succeed(
            f"tpm2sh import --loadable --lock --subkey {subkey} "
            "--policy 'secret(01500041) and cc(sign)' "
            "-I /root/subkeys.pgp -O /etc/tpm2cd/sign.tpm 81000001"
        )
        # The certificate is public; the key is only readable by root.
        machine.succeed("chmod 755 /etc/tpm2cd; chmod 644 /etc/tpm2cd/card.pgp; chmod 600 /etc/tpm2cd/sign.tpm")
        machine.succeed("rm -rf /root/offline /root/subkeys.pgp")

    with subtest("the services start"):
        machine.succeed("systemctl start tpm2cd.service")
        machine.require_unit_state("tpm2cd.service", "active")
        machine.require_unit_state("tpm2cd-pcscd.service", "active")

    with subtest("the reader is isolated"):
        machine.succeed("test \"$(stat -c '%a %U' /run/tpm2cd/pcscd.comm)\" = '600 alice'")
        machine.fail("ss -Htln | grep 35963")

    def setup_gnupg(user):
        machine.succeed(as_user(user, "mkdir -p -m 700 ~/.gnupg"))
        for name, line in [
            ("gpg-agent.conf", "scdaemon-program /run/current-system/sw/bin/tpm2cd-scdaemon"),
            ("gpg-agent.conf", "allow-loopback-pinentry"),
            ("scdaemon.conf", "disable-ccid"),
            ("scdaemon.conf", "pcsc-shared"),
            ("scdaemon.conf", "reader-port Virtual PCD 00 00"),
            ("gpg.conf", "personal-digest-preferences SHA256"),
        ]:
            machine.succeed(as_user(user, f"echo {line} >> ~/.gnupg/{name}"))
        machine.succeed(as_user(user, "gpg --batch --import /etc/tpm2cd/card.pgp"))

    with subtest("the configured user can sign with the card"):
        setup_gnupg("alice")
        assert subkey in machine.succeed(as_user("alice", "gpg --with-colons --card-status"))
        machine.succeed(as_user("alice", "echo hello > message"))
        machine.succeed(as_user(
            "alice",
            f"gpg --batch --pinentry-mode loopback --passphrase {PIN} -u {subkey}! --detach-sign message",
        ))
        machine.succeed(as_user("alice", "gpg --verify message.sig message"))

    with subtest("other users cannot reach the card"):
        setup_gnupg("bob")
        machine.fail(as_user("bob", "gpg --card-status"))

    with subtest("restarting brings the whole stack back"):
        machine.succeed("systemctl stop tpm2cd.service")
        machine.wait_until_fails("systemctl is-active tpm2cd-pcscd.service")
        machine.wait_until_fails("test -e /run/tpm2cd/pcscd.comm")
        machine.succeed("systemctl start tpm2cd.service")
        machine.succeed(as_user("alice", "gpgconf --kill all"))
        machine.wait_until_succeeds(as_user("alice", "gpg --card-status"))

    with subtest("switching to a configuration for another user hands over the card"):
        machine.succeed("/run/current-system/specialisation/bob/bin/switch-to-configuration test")
        machine.require_unit_state("tpm2cd.service", "active")
        machine.require_unit_state("tpm2cd-pcscd.service", "active")
        machine.succeed("test \"$(stat -c '%a %U' /run/tpm2cd/pcscd.comm)\" = '600 bob'")
        machine.succeed(as_user("bob", "gpgconf --kill all"))
        machine.wait_until_succeeds(as_user("bob", "gpg --card-status"))
        machine.succeed(as_user("alice", "gpgconf --kill all"))
        machine.fail(as_user("alice", "gpg --card-status"))
  '';
}
