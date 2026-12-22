{
  home-manager.sharedModules = [
    ({pkgs, ...}: {
      programs.git.settings = {
        user.signingKey = "E52DA6A2FA3247526E01B7010E4139BDC3163C05";
        commit.gpgSign = true;
        tag.gpgSign = true;
        gpg.program = "gpg2";
      };

      home.packages = with pkgs; [
        gnupg
        pinentry-qt
      ];

      services.gpg-agent = {
        enable = true;
        # Git also signs from GUI clients and agents that have no terminal;
        # pinentry-tty can only prompt on a terminal, so those commits failed.
        pinentry.package = pkgs.pinentry-qt;
        enableSshSupport = true;
      };
    })
  ];
}
