{ config, self, ... }:
{
  flake.modules.nixos.niri =
    {
      pkgs,
      lib,
      config,
      ...
    }:
    {
      imports = [ self.modules.nixos.noctalia ];
      programs.niri = {
        # aligh waybar rpc etc
        package = pkgs.niri;
        enable = true;
      };
      services.displayManager.sessionPackages = [ pkgs.niri ];
      systemd.services.display-manager.environment.XDG_CURRENT_DESKTOP = "X-NIXOS-SYSTEMD-AWARE";
      services.displayManager.ly = {
        enable = true;
        settings = {
          animation = "dur_file";
          bigclock = "en";
          full_color = true;
          save = true;
          load = true;
          # auto_login_session = "Niri";
          # auto_login_user = config.identity.user;
          default_login = "password";
          dur_file_path = "${
            pkgs.fetchFromGitea {
              domain = "codeberg.org";
              owner = "fairyglade";
              repo = "ly-community";
              rev = "2f22cfaf7d17598c8f60f562d56e16d74b6c99ab";
              hash = "sha256-BQhlvWmEkXNpbUgtGBzbHjdQwRa2jxHhBBNu8sVzIDQ=";
            }
          }/animations/dur/blackhole-smooth-240x67.dur";
        };
      };
      services.gnome.gnome-keyring.enable = true;
      services.oo7.enable = false;
      security.pam.services = {
        ly.enableGnomeKeyring = true;
        # greetd.enableGnomeKeyring = true;
        login.enableGnomeKeyring = true;
      };

      systemd.services.display-manager.preStart = lib.mkAfter ''
        mkdir -p /var/lib/ly
        ln -sf /etc/ly/config.ini /var/lib/ly/config.ini
      '';
      systemd.services.display-manager.script = lib.mkForce "exec /run/current-system/sw/bin/ly --config /var/lib/ly";
      xdg.portal.config.niri."org.freedesktop.impl.portal.Secret" = lib.mkForce (
        if config.services.oo7.enable then "oo7-portal" else "gnome-keyring"
      );
      # services.gnome.gcr-ssh-agent.enable = true;
      environment.systemPackages = [
        # pkgs.show-current-ws
        pkgs.rbw
        pkgs.niri-computer-use
        pkgs.grim
        # pkgs.shpool-mux
      ];
      hjem.users.${config.identity.user} = {
        files.".agents/skills/niri-computer-use".source =
          "${pkgs.niri-computer-use}/share/niri-computer-use/skills/niri-computer-use";
        xdg.data.files."noctalia/plugins/niri-computer-use".source =
          "${pkgs.niri-computer-use}/share/niri-computer-use/noctalia/niri-computer-use";
      };
      environment.sessionVariables = {
        SSH_AUTH_SOCK = "\${XDG_RUNTIME_DIR}/rbw/ssh-agent-socket";
      };

      systemd.user = {
        sockets.shpool = {
          description = "Shpool - Shell Session Pool Socket";
          socketConfig = {
            ListenStream = "%t/shpool/shpool.socket";
            DirectoryMode = "0700";
          };
          wantedBy = [ "sockets.target" ];
        };
        services = {

          rbw = {
            description = "Bitwarden CLI (rbw) unlock and start Agent";

            wantedBy = [ "graphical-session.target" ];
            after = [ "niri.service" ];
            partOf = [ "graphical-session.target" ];
            path = [ pkgs.rbw ];

            serviceConfig = {
              ExecStart = "${pkgs.rbw}/bin/rbw-agent --no-daemonize";
              ExecStartPost = "${pkgs.rbw}/bin/rbw unlock";
              Restart = "always";
              RestartSec = "5s";
              RuntimeDirectory = "rbw";
              RuntimeDirectoryMode = "0700";
            };
          };
          shpool = {
            description = "Shpool - Shell Session Pool";
            requires = [ "shpool.socket" ];
            after = [ "shpool.socket" ];
            serviceConfig = {
              Type = "simple";
              ExecStart = "${pkgs.shpool}/bin/shpool -c ${pkgs.writeText "config.toml" "prompt_prefix=\"\""} daemon";
              KillMode = "mixed";
              TimeoutStopSec = "2s";
              SendSIGHUP = "yes";
              Environment = [ "RUST_LOG=info" ];
            };
            wantedBy = [ "default.target" ];
          };
          niri-flake-polkit = {
            description = "PolicyKit Authentication Agent provided by niri-flake";
            wantedBy = [ "niri.service" ];
            after = [ "graphical-session.target" ];
            partOf = [ "graphical-session.target" ];
            serviceConfig = {
              Type = "simple";
              ExecStart = "${pkgs.kdePackages.polkit-kde-agent-1}/libexec/polkit-kde-authentication-agent-1";
              Restart = "on-failure";
              RestartSec = 1;
              TimeoutStopSec = 10;
            };
          }; # swaybg = {
          #   wantedBy = [ "niri.service" ];
          #   wants = [ "graphical-session.target" ];
          #   after = [ "graphical-session.target" ];
          #   serviceConfig = {
          #     ExecStart =
          #       let
          #         img = pkgs.fetchurl {
          #           url = "https://s3.nyaw.xyz/misskey//92772482-aef9-44e8-b1e2-1d49753a72fc.jpg";
          #           hash = "sha256-Y9TJ/xQQhqWq3t2wn1gS4NPGpuz1m7nu1ATcWWPKPW8=";
          #         };
          #       in
          #       "${lib.getExe pkgs.swaybg} -i ${img} -m fill";
          #     Restart = "on-failure";
          #   };
          # };
          # waybar = {
          #   wantedBy = [ "niri.service" ];
          #   wants = [ "graphical-session.target" ];
          #   after = [ "graphical-session.target" ];
          #   # path = [ (lib.makeBinPath [ pkgs.niri ]) ];
          #   serviceConfig = {
          #     ExecStart = lib.getExe pkgs.waybar;
          #     Restart = "on-failure";
          #   };
          # };
          vicinae-server = {
            wantedBy = [ "niri.service" ];
            wants = [ "graphical-session.target" ];
            after = [ "graphical-session.target" ];
            requires = [ "dbus.socket" ];
            path = [ (lib.makeBinPath [ pkgs.niri ]) ];
            serviceConfig = {
              ExecStart = "${lib.getExe pkgs.vicinae} server";
              ExecReload = "${pkgs.coreutils}/bin/kill -HUP $MAINPID";
              Environment = [
                "USE_LAYER_SHELL=1"
                "PATH=/run/wrappers/bin:/home/${config.identity.user}/.local/share/flatpak/exports/bin:/var/lib/flatpak/exports/bin:/home/${config.identity.user}/.nix-profile/bin:/nix/profile/bin:/home/${config.identity.user}/.local/state/nix/profile/bin:/etc/profiles/per-config.identity.user/${config.identity.user}/bin:/nix/var/nix/profiles/default/bin:/run/current-system/sw/bin"
              ];
              Restart = "always";
              RestartSec = 5;
              KillMode = "process";
            };
          };
        };
      };
    };
}
