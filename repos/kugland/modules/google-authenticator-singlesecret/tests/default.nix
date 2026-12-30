# Boots a VM where sudo asks for a verification code, and checks which codes it
# takes. The secret is created with the setup script, as a user would do it.
{ pkgs }:
{
  google-authenticator-singlesecret = pkgs.testers.runNixOSTest {
    name = "google-authenticator-singlesecret";
    globalTimeout = 5 * 60;
    # The module patches the package in an overlay.
    node.pkgsReadOnly = false;

    nodes.machine =
      { pkgs, ... }:
      {
        imports = [ ../. ];
        security.google-authenticator-singlesecret.enable = true;
        security.pam.services.sudo.googleAuthenticator.enable = true;
        environment.systemPackages = [ pkgs.oath-toolkit ];
        users.users.alice = {
          isNormalUser = true;
          extraGroups = [ "wheel" ];
          password = "right-password";
        };
      };

    testScript = ''
      SECRET = "/var/lib/totp-auth/secret"


      def code(secret):
          return machine.succeed(f"oathtool --totp --base32 {secret}").strip()


      def sudo(code):
          """Whether alice becomes root with the right password and this code."""
          status, output = machine.execute(
              f"printf '%s\\n' right-password {code}"
              " | runuser -u alice -- sudo -k -S id -u 2>/tmp/sudo-errors"
          )
          machine.log(machine.succeed("cat /tmp/sudo-errors"))
          return status == 0 and output.strip() == "0"


      def assert_alice_cannot_read_secret():
          machine.succeed(f"test -s {SECRET}")
          machine.fail(f"runuser -u alice -- cat {SECRET}")
          owner = machine.succeed(f"stat -c %U {SECRET}").strip()
          assert owner == "totp-auth", owner


      machine.wait_for_unit("multi-user.target")

      with subtest("Nobody gets in before there is a secret"):
          assert not sudo("123456")

      with subtest("The setup script creates a secret that alice cannot read"):
          # Any key, time-based codes, skip the confirmation, write the file, forbid
          # reuse, keep the short time window, and do not limit the attempts, as
          # there are many below.
          machine.succeed(
              "printf ' y\\n-1\\ny\\ny\\nn\\nn\\n' | setup-google-authenticator-singlesecret.sh"
          )
          assert_alice_cannot_read_secret()

      secret = machine.succeed(f"head -n 1 {SECRET}").strip()

      with subtest("A wrong code is refused"):
          assert not sudo(f"{(int(code(secret)) + 1) % 1000000:06}")

      with subtest("A secret of alice's own is not used"):
          # The unpatched module reads this file, which alice can write.
          machine.succeed(
              "runuser -u alice -- google-authenticator -t -d -f -C -u -w 3 -q"
              " -s /home/alice/.google_authenticator"
          )
          own_secret = machine.succeed("head -n 1 /home/alice/.google_authenticator").strip()
          assert own_secret != secret
          assert not sudo(code(own_secret))

      with subtest("The right code is accepted, but only once"):
          right_code = code(secret)
          assert sudo(right_code)
          assert not sudo(right_code)

      with subtest("The secret is still private after it is used"):
          # The PAM module replaces the file to remember the codes that were used.
          assert_alice_cannot_read_secret()
    '';
  };
}
