# System-wide sendmail through msmtp, so that daemons (mdadm, ...) can send
# alert emails.
{
  config,
  lib,
  ...
}: let
  inherit
    (lib)
    mkEnableOption
    mkIf
    mkOption
    ;

  cfg = config.my.services.msmtp;
in {
  options.my.services.msmtp = let
    inherit (lib) types;
  in {
    enable = mkEnableOption "system-wide sendmail through msmtp";

    user = mkOption {
      type = types.str;
      example = "hades@alarsyo.net";
      description = ''
        Migadu mailbox used to authenticate, also used as the sender address
      '';
    };

    passwordFile = mkOption {
      type = types.path;
      description = ''
        Path to a file containing the mailbox's password. Only users able to
        read it can send mail.
      '';
    };
  };

  config = mkIf cfg.enable {
    programs.msmtp = {
      enable = true;
      setSendmail = true;
      defaults = {
        syslog = true;
        tls_trust_file = "/etc/ssl/certs/ca-certificates.crt";
      };
      accounts.default = {
        host = "smtp.migadu.com";
        port = 465;
        tls = true;
        tls_starttls = false;
        auth = true;
        user = cfg.user;
        from = cfg.user;
        passwordeval = "cat ${cfg.passwordFile}";
      };
    };
  };
}
