# Pre-upgrade dovecot 2.3 config, booted first to test that 2.4 can read its mail.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib) mkForce;
  cert = config.security.acme.certs."liam.dis8.net".directory;
  passwd = config.sops.secrets."dovecot-passwd".path;
  sieveScript = config.vacu.liam-sieve-script;
in
{
  specialisation.dovecot23.configuration = {
    services.dovecot2 = {
      package =
        mkForce
          (import pkgs.path {
            inherit (pkgs) system;
            config.permittedInsecurePackages = [
              "dovecot-2.3.21.1"
              "dovecot-pigeonhole-0.5.21.1"
            ];
          }).dovecot_2_3;
      sieve = {
        extensions = [
          "fileinto"
          "mailbox"
          "editheader"
          "vnd.dovecot.debug"
        ];
        scripts.before = sieveScript;
      };
      imapsieve.mailbox = [
        {
          name = "*";
          causes = [
            "APPEND"
            "COPY"
            "FLAG"
          ];
          before = sieveScript;
        }
      ];
      settings = {
        dovecot_config_version = mkForce null;
        dovecot_storage_version = mkForce null;
        ssl_server_key_file = mkForce null;
        ssl_server_cert_file = mkForce null;
        ssl_server_prefer_ciphers = mkForce null;
        auth_allow_cleartext = mkForce null;
        auth_username_format = mkForce null;
        mail_driver = mkForce null;
        mail_path = mkForce null;
        mail_log_events = mkForce null;
        mail_log_fields = mkForce null;
        sieve_plugins = mkForce null;
        sieve_extensions = mkForce null;
        "mailbox *" = mkForce null;
        "userdb passwd-file" = mkForce null;
        "passdb passwd-file" = mkForce null;

        ssl_key = "<${cert}/key.pem";
        ssl_cert = "<${cert}/full.pem";
        protocols = mkForce "imap lmtp sieve";
        mail_location = "mdbox:~/mail";
        mail_home = mkForce "/var/lib/mail/%n";
        mail_plugins = mkForce "$mail_plugins notify mail_log";
        disable_plaintext_auth = true;
        "protocol lmtp" = mkForce {
          postmaster_address = "postmaster@shelvacu.com";
          mail_plugins = "$mail_plugins sieve";
        };
        "protocol imap" = mkForce { mail_plugins = "$mail_plugins imap_sieve"; };
        userdb = {
          driver = "passwd-file";
          args = "username_format=%n ${passwd}";
          override_fields = "uid=vmail gid=vmail user=%n";
        };
        passdb = {
          driver = "passwd-file";
          args = "username_format=%n ${passwd}";
          override_fields = "user=%n";
        };
        plugin = {
          sieve_plugins = [ "sieve_imapsieve" ];
          mail_log_events = "delete undelete expunge save copy mailbox_create mailbox_delete mailbox_rename flag_change";
          mail_log_fields = "uid box msgid size from";
        };
      };
    };
  };
}
