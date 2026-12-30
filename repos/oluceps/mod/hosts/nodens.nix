{
  self,
  inputs,
  ...
}:
{
  os.nodens.module =
    {
      config,
      pkgs,
      lib,
      ...
    }:
    {
      imports =
        with self.modules;
        (
          (with generic; [
            data
            fn
          ])
          ++ (with nixos; [
            overlay
            identity
            openssh
            earlyoom
            vaultix
            shared-modules
            users
            sudo
            ephemeral-root
            base
            plugIn
            vxlan-mesh
            unlock-gate
            yggdrasil
            earlyoom
            chrony
            # sing-server
            # xray
            # mc
            stalwart
            wgmesh
            # adonbox
            proxypool
            arti
            xlg

          ])
        )
        ++ [
          (inputs.nixpkgs + "/nixos/modules/installer/scan/not-detected.nix")
          (inputs.nixpkgs + "/nixos/modules/profiles/qemu-guest.nix")
        ];

      identity.user = "elen";
      xlg = {
        usIPv4 = "75.72.32.10";
      };
      # xray.configFile = config.vaultix.secrets.xray.path;
      wgmesh = {
        configFile = "/var/lib/wgmesh/config.json";
        image = "ghcr.io/asoul-rec/wg-mesh:master@sha256:4a22da9332b01c2fa70dc9df2d82342880881f9dcf05f68cde308a2517b1b496";
      };

      zramSwap.enable = false;
      system = {
        # This headless machine uses to perform heavy task.
        # Running database and web services.
        stateVersion = "25.05";
      };
      boot = {
        zswap = {
          enable = true;
          compressor = "zstd";
          zpool = "zsmalloc";
          maxPoolPercent = 10;
          shrinkerEnabled = true;
        };
        supportedFilesystems = [ ];
        kernelModules = [ "tcp_bbr" ];
        loader = {
          efi = {
            canTouchEfiVariables = true;
            efiSysMountPoint = "/efi";
          };
          systemd-boot.enable = true;
          timeout = 3;
        };

        kernelPackages = pkgs.linuxPackages_testing;
        kernelParams = [
          "audit=0"
          "net.ifnames=0"
          "console=ttyS0"
          "earlyprintk=ttyS0"
          "rootdelay=300"
          "19200n8"
        ];
        initrd = {
          compressor = "zstd";
          compressorArgs = [
            "-19"
            "-T0"
          ];
        };

      };
      environment.etc."alloy/config.alloy".text = ''
        discovery.relabel "journal" {
          targets = []
          rule {
            source_labels = ["__journal__systemd_unit"]
            target_label  = "unit"
          }
        }
        loki.source.journal "sshd" {
          forward_to    = [loki.write.default.receiver]
          relabel_rules = discovery.relabel.journal.rules
          matches       = "_SYSTEMD_UNIT=sshd.service"
          max_age       = "12h0m0s"
          labels        = {
            host = "${config.networking.hostName}",
            job  = "systemd-journal",
          }
        }
        loki.source.journal "sudo" {
          forward_to    = [loki.write.default.receiver]
          relabel_rules = discovery.relabel.journal.rules
          matches       = "_COMM=sudo"
          max_age       = "12h0m0s"
          labels        = {
            host = "${config.networking.hostName}",
            job  = "systemd-journal",
          }
        }
        loki.source.journal "autopeer" {
          forward_to    = [loki.write.default.receiver]
          relabel_rules = discovery.relabel.journal.rules
          matches       = "_SYSTEMD_UNIT=autopeer.service"
          max_age       = "12h0m0s"
          labels        = {
            host = "${config.networking.hostName}",
            job  = "systemd-journal",
          }
        }
        loki.write "default" {
          endpoint {
            url = "http://127.0.0.1:13030/loki/api/v1/push"
          }
          external_labels = {}
        }
      '';

      systemd = {
        enableEmergencyMode = false;
        settings.Manager = {
          RebootWatchdogSec = "20s";
          RuntimeWatchdogSec = "30s";
        };
      };
      services = {
        alloy.enable = true;

        hysteria.instances.main = {
          enable = true;
          serve = true;
          configFile = config.vaultix.secrets.hy.path;
          openFirewall = 4500;
        };
        # dnsproxy.settings = lib.mkForce {
        #   bootstrap = [
        #     "1.1.1.1"
        #     "8.8.8.8"
        #   ];
        #   listen-addrs = [ "0.0.0.0" ];
        #   listen-ports = [ 53 ];
        #   upstream-mode = "load_balance";
        #   upstream = [
        #     "1.1.1.1"
        #     "8.8.8.8"
        #     "https://dns.google/dns-query"
        #   ];
        # };
        metrics.enable = true;
      };

      nixpkgs = {
        hostPlatform = "aarch64-linux";
        overlays = [
          self.overlays.default
        ];
        config = {
          allowUnsupportedSystem = true;
          allowUnfree = true;
          permittedInsecurePackages = [
            "olm-3.2.16"
          ];
        };
      };
    };
}
