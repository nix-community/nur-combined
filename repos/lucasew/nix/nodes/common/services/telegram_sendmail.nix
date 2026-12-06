{
  lib,
  self,
  pkgs,
  config,
  ...
}:
let
  inherit (lib) mkForce mkIf;
  # Upstream calls pkgs.buildGoModule (Go 1.26). go.mod requires 1.27.2.
  telegramSendmailModule = import "${self.inputs.telegram-sendmail}/nixos-module.nix";

  # 26.11 refuses script sources for security wrappers (env injection), while
  # the upstream module wraps a shell script. Wrap that script in a C launcher.
  sendmailElf =
    pkgs.runCommandLocal "sendmail-elf" { nativeBuildInputs = [ pkgs.makeBinaryWrapper ]; }
      ''
        makeBinaryWrapper ${lib.escapeShellArg (toString config.services.mail.sendmailSetuidWrapper.source)} $out/bin/sendmail
      '';
in
{
  imports = [
    (
      args:
      telegramSendmailModule (
        args
        // {
          pkgs = pkgs // {
            buildGoModule = pkgs.buildGo127Module;
          };
        }
      )
    )
  ];

  config = mkIf config.services.telegram-sendmail.enable {
    security.wrappers.sendmail.source = mkForce "${sendmailElf}/bin/sendmail";

    services.telegram-sendmail.credentialFile = "/var/run/secrets/telegram-sendmail";

    # root-owned: DynamicUser service has no stable system user; systemd reads
    # EnvironmentFile as root before starting the unit.
    sops.secrets.telegram-sendmail = {
      sopsFile = ../../../../secrets/telegram_sendmail.env;
      format = "dotenv";
      mode = "0400";
    };
  };
}
