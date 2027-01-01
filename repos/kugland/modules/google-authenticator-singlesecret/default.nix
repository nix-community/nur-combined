{
  pkgs,
  lib,
  config,
  ...
}:
let
  cfg = config.security.google-authenticator-singlesecret;
  setupScript = pkgs.writeShellApplication {
    name = "setup-google-authenticator-singlesecret.sh";
    runtimeInputs = with pkgs; [
      coreutils
      google-authenticator
      toilet
    ];
    text = ''
      if [[ $(id -u) -ne 0 ]]; then
        echo "This script must be run as root"
        exit 1
      fi

      echo -e "\n\n\n\n\n"
      toilet --termwidth -f smblock \
        $'      Now create your secret\nMake sure no one is watching!'
      echo -e "\n\n\n\n\n"
      echo -e "\033[31mIf you leave this root shell, you might not be able to easily get back in!"
      echo -e "\033[0m\n\n"
      echo "Press any key to continue"
      read -r -n 1 -s

      # Setup Google Authenticator
      google-authenticator -s "${cfg.secret-dir}/secret"

      # Set permissions
      chown -R ${cfg.user}:${cfg.user} "${cfg.secret-dir}"
      chmod 0700 "${cfg.secret-dir}"
      chmod 0400 "${cfg.secret-dir}/secret"
    '';
  };
in
{
  options = {
    security.google-authenticator-singlesecret = {
      enable = lib.mkEnableOption "Enable Google Authenticator (single secret)";
      user = lib.mkOption {
        type = lib.types.str;
        default = "totp-auth";
        description = "User to run Google Authenticator as";
      };
      secret-dir = lib.mkOption {
        type = lib.types.str;
        default = "/var/lib/totp-auth";
        description = "Secret to use for Google Authenticator";
      };
      echo = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Echo the code when typing it";
      };
    };

    # Merged with the option in nixpkgs, to reach every service that uses the module.
    security.pam.services = lib.mkOption {
      type = lib.types.attrsOf (
        lib.types.submodule (
          { config, ... }:
          {
            config = lib.mkIf (cfg.enable && config.googleAuthenticator.enable) {
              rules.auth.google_authenticator.settings = {
                inherit (cfg) user;
                secret = "${cfg.secret-dir}/secret";
                echo_verification_code = cfg.echo;
              };
            };
          }
        )
      );
    };
  };
  config = lib.mkIf cfg.enable {
    users = {
      users.${cfg.user} = {
        isSystemUser = true;
        description = "User to run Google Authenticator as";
        home = cfg.secret-dir;
        createHome = true;
        homeMode = "0700";
        group = cfg.user;
        shell = "${pkgs.shadow}/bin/nologin";
        hashedPassword = "!";
      };
      groups.${cfg.user} = { };
    };
    environment.systemPackages = [
      pkgs.google-authenticator
      setupScript
    ];
  };
}
