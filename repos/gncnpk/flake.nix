{
  description = "Low-interaction IIS honeypot for defensive research and detection";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, flake-utils }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = nixpkgs.legacyPackages.${system};
        iis-honeypot = pkgs.stdenvNoCC.mkDerivation {
          pname = "iis-honeypot";
          version = "1.0.3";
          src = ./.;
          dontBuild = true;
          installPhase = ''
            runHook preInstall
            install -Dm755 iis-honeypot.py $out/bin/iis-honeypot.py
            install -Dm644 iis_fixtures.py $out/bin/iis_fixtures.py
            install -Dm644 iisstart.png $out/share/iis-honeypot/iisstart.png
            install -Dm644 iisstart.png $out/bin/iisstart.png
            install -Dm644 iis-honeypot.conf.example $out/share/iis-honeypot/iis-honeypot.conf.example
            install -Dm644 README.md $out/share/doc/iis-honeypot/README.md
            install -Dm644 SECURITY.md $out/share/doc/iis-honeypot/SECURITY.md
            install -Dm644 LICENSE $out/share/licenses/iis-honeypot/LICENSE
            if [ -f iis-honeypot.1 ]; then
              install -Dm644 iis-honeypot.1 $out/share/man/man1/iis-honeypot.1
            fi
            cat > $out/bin/iis-honeypot <<WRAPPER
            #!${pkgs.runtimeShell}
            exec ${pkgs.python3}/bin/python3 $out/bin/iis-honeypot.py "\$@"
            WRAPPER
            chmod +x $out/bin/iis-honeypot
            runHook postInstall
          '';
          meta = with pkgs.lib; {
            description = "Low-interaction IIS honeypot for defensive research and detection";
            homepage = "https://github.com/gncnpk/nemesiis-honeypot";
            license = licenses.mit;
            maintainers = [ ];
            mainProgram = "iis-honeypot";
            platforms = platforms.unix;
          };
        };
      in
      {
        packages.default = iis-honeypot;
        packages.iis-honeypot = iis-honeypot;
        apps.default = {
          type = "app";
          program = "${iis-honeypot}/bin/iis-honeypot";
        };
      }) // {
      nixosModules.default = { config, lib, pkgs, ... }:
        let
          cfg = config.services.iis-honeypot;
        in
        {
          options.services.iis-honeypot = {
            enable = lib.mkEnableOption "iis-honeypot low-interaction IIS honeypot";
            package = lib.mkOption {
              type = lib.types.package;
              default = self.packages.${pkgs.system}.default;
              description = "iis-honeypot package to use.";
            };
            host = lib.mkOption {
              type = lib.types.str;
              default = "0.0.0.0";
              description = "Address to listen on.";
            };
            port = lib.mkOption {
              type = lib.types.port;
              default = 8081;
              description = "Port to listen on.";
            };
            configFile = lib.mkOption {
              type = lib.types.nullOr lib.types.path;
              default = null;
              description = "Optional config file path. Reporting is off by default.";
            };
            openFirewall = lib.mkOption {
              type = lib.types.bool;
              default = false;
              description = "Open the honeypot port in the firewall.";
            };
          };
          config = lib.mkIf cfg.enable {
            systemd.services.iis-honeypot = {
              description = "Low-interaction IIS honeypot";
              wantedBy = [ "multi-user.target" ];
              after = [ "network-online.target" ];
              wants = [ "network-online.target" ];
              serviceConfig = {
                ExecStart = "${cfg.package}/bin/iis-honeypot --host ${cfg.host} --port ${toString cfg.port}"
                  + lib.optionalString (cfg.configFile != null) " --config ${cfg.configFile}";
                DynamicUser = true;
                StateDirectory = "iis-honeypot";
                WorkingDirectory = "/var/lib/iis-honeypot";
                Restart = "on-failure";
                NoNewPrivileges = true;
                PrivateTmp = true;
                ProtectSystem = "strict";
                ProtectHome = true;
              };
            };
            networking.firewall.allowedTCPPorts = lib.mkIf cfg.openFirewall [ cfg.port ];
          };
        };
    };
}
