{
  self,
  inputs,
  ...
}:
{
  os.hastur.module =
    {
      config,
      pkgs,
      lib,
      ...
    }:
    let
      openrgbSettings =
        pkgs.runCommand "hastur-openrgb-settings.json"
          {
            nativeBuildInputs = [
              pkgs.jq
              pkgs.openrgb
            ];
          }
          ''
            export HOME="$TMPDIR"
            mkdir settings
            openrgb --config "$PWD/settings" --noautoconnect --list-devices >/dev/null
            jq -e --arg detector 'Gigabyte RGB Fusion 2 USB' '
              select(.Detectors.detectors | has($detector))
              | .Detectors.detectors |= with_entries(.value = (.key == $detector))
            ' settings/OpenRGB.json > "$out"
          '';
    in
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
            incus
            vaultix
            shared-modules
            users
            sudo
            ephemeral-root-full
            gui
            oo7-session
            base
            dev
            plugIn
            vxlan-mesh
            unlock-approve
            yggdrasil
            # dae
            # honk
            # limes
            secureboot
            home
            chrony
            prometheus
            # xray
            june
            vocat
            artex
            magpie
            gamepad
            # h3image
            # ipex
            scx
          ])
        )
        ++ [
          (inputs.nixpkgs + "/nixos/modules/installer/scan/not-detected.nix")
          inputs.owly.nixosModules.default
        ];

      identity.user = "riro";
      services.oo7-session = {
        defaultKeyring = "Default_Keyring";
        requiredKeyrings = [ "login" ];
      };
      incus.bridgeAddr = "fdcc:1::1/64";
      # xray.configFile = config.vaultix.secrets.xray-cli.path;

      environment.systemPackages = [
        pkgs.nvtopPackages.intel
        pkgs.chafa
        pkgs.mcp-grafana
        # pkgs.texlive.combined.scheme-full
      ];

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
        		comm = "sudo",
        	}
        }
        loki.write "default" {
        	endpoint {
            url = "http://127.0.0.1:13030/loki/api/v1/push"
        	}
        	external_labels = {}
        }
      '';

      system = {
        # This headless machine uses to perform heavy task.
        # Running database and web services.

        stateVersion = "24.11";
      };
      boot = {
        # binfmt.emulatedSystems = [ "aarch64-linux" ];
        zswap = {
          enable = true;
          compressor = "lz4";
          zpool = "zsmalloc";
          maxPoolPercent = 30;
          shrinkerEnabled = true;
        };
        kernel.sysctl = {
          "vm.swappiness" = lib.mkForce 130;
          "vm.vfs_cache_pressure" = lib.mkForce 75;
          "vm.dirty_background_bytes" = lib.mkForce 67108864;
          "vm.dirty_bytes" = lib.mkForce 268435456;
        };
        kernel.sysfs.kernel.mm = {
          lru_gen.min_ttl_ms = 500;
          transparent_hugepage.defrag = "defer";
        };
        lanzaboote.measuredBoot = {
          enable = true;
          pcrs = [
            0
            4
            7
          ];
          autoCryptenroll = {
            enable = true;
            device = config.boot.initrd.luks.devices."cryptroot".device;
          };
        };
        loader.efi = {
          canTouchEfiVariables = true;
          efiSysMountPoint = "/efi";
        };

        initrd = {
          availableKernelModules = [
            "nvme"
            "xhci_pci"
            "usb_storage"
            "usbhid"
            "sd_mod"
          ];
        };
        kernelModules = [
          # The firmware owns the RAM's SMBus and exposes GSA1 methods for it.
          "acpi_call"
          "kvm-amd"
          "wacom"
        ];
        extraModulePackages = with config.boot.kernelPackages; [
          acpi_call
          v4l2loopback
        ];
        extraModprobeConfig = ''
          options v4l2loopback devices=1 video_nr=1 card_label="OBS Virtual Camera" exclusive_caps=1
        '';
        kernelPackages =
          # (inputs.nix-cachyos-kernel.mkFixedVersionKernelWith pkgs).linuxPackages-cachyos-latest-lto;
          # inputs'.nix-cachyos-kernel.linuxPackages-cachyos-latest-lto-zen4;
          # let
          #   helpers = pkgs.callPackage "${inputs.nix-cachyos-kernel.outPath}/helpers.nix" { };

          #   rawKernel = pkgs.cachyosKernels.linux-cachyos-bore-lto.override {
          #     pname = "linux-cachyos-custom-kernel";
          #     processorOpt = "zen4";
          #     extraMakeFlags = [ "KCFLAGS=-march=znver5" ];
          #   };
          # in
          # helpers.kernelModuleLLVMOverride (pkgs.linuxKernel.packagesFor rawKernel);
          pkgs.linuxPackages_testing;
        blacklistedKernelModules = [ "hid_nintendo" ];
        kernelParams = [
          "amd_pstate=active"
          "amd_iommu=on"
          "random.trust_cpu=off"
        ];

      };
      powerManagement.resumeCommands = ''
        ${config.systemd.package}/bin/systemctl start --no-block hastur-rgb-off.service
      '';
      systemd = {
        slices = {
          user.sliceConfig.MemoryLow = "512M";
          "user-1000".sliceConfig = {
            MemoryLow = "512M";
            CPUWeight = 200;
          };
          "user-950".sliceConfig = {
            CPUWeight = 40;
            IOWeight = 40;
          };
          "system-microvm".sliceConfig = {
            CPUWeight = 30;
            IOWeight = 30;
          };
          "system-lix".sliceConfig = {
            MemoryAccounting = true;
            MemoryHigh = "8G";
            MemoryMax = "10G";
            CPUWeight = 20;
            IOWeight = 20;
          };
        };
        units."user@1000.service.d/10-hastur-desktop.conf".text = ''
          [Service]
          MemoryLow=512M
          CPUWeight=200
        '';
        services."nix-daemon@" = {
          environment.TMPDIR = "/var/tmp/nix-daemon";
          serviceConfig.OOMScoreAdjust = 500;
        };
        services."lix-daemon-xp1@" = {
          overrideStrategy = "asDropin";
          enableDefaultPath = false;
          environment.TMPDIR = "/var/tmp/nix-daemon";
          serviceConfig.OOMScoreAdjust = 500;
        };
        services.scx_loader.restartTriggers = [
          config.environment.etc."scx_loader.toml".source
        ];
        services.incus.serviceConfig = {
          CPUWeight = 30;
          IOWeight = 30;
          Nice = 5;
        };
        services.victoriametrics.serviceConfig = {
          CPUWeight = 30;
          IOWeight = 30;
        };
        services.alloy.serviceConfig = {
          CPUWeight = 30;
          IOWeight = 30;
        };
        services.syncthing.serviceConfig = {
          CPUWeight = 30;
          IOWeight = 30;
        };
        services.snapy-persist.serviceConfig = {
          CPUSchedulingPolicy = "idle";
          IOSchedulingClass = "idle";
          Nice = 19;
        };
        services.snapy-var.serviceConfig = {
          CPUSchedulingPolicy = "idle";
          IOSchedulingClass = "idle";
          Nice = 19;
        };
        services.iscsid = {
          # iscsid.conf is provided declaratively in the read-only /etc overlay.
          preStart = lib.mkForce "";
          serviceConfig.StateDirectory = "iscsi";
        };
        services.iscsi.serviceConfig.StateDirectory = "iscsi";
        services.hastur-rgb-off = {
          description = "Turn off motherboard and DDR5 RGB lighting";
          wantedBy = [ "multi-user.target" ];
          after = [
            "systemd-modules-load.service"
            "systemd-udev-trigger.service"
          ];
          serviceConfig = {
            Type = "oneshot";
            RuntimeDirectory = "hastur-rgb-off";
            RuntimeDirectoryMode = "0700";
            TimeoutStartSec = "20s";
          };
          script = ''
            install -m 0600 ${openrgbSettings} "$RUNTIME_DIRECTORY/OpenRGB.json"
            status=0
            if ${config.systemd.package}/bin/udevadm wait --timeout=5 \
              /dev/input/by-id/usb-ITE_Tech._Inc._GIGABYTE_Device-hidraw &&
              ${lib.getExe pkgs.openrgb} --config "$RUNTIME_DIRECTORY" --noautoconnect \
                --device 'B850M AORUS ELITE WIFI6E ICE' --mode static --color 000000 --brightness 0; then
              echo 'Motherboard RGB set to black at zero brightness'
            else
              status=1
            fi
            ${lib.getExe pkgs.python3} ${../../script/hastur-ram-rgb-off.py} || status=1
            exit "$status"
          '';
        };
        enableEmergencyMode = false;
        # random encrypted swap
        sleep.settings.Sleep.AllowHibernation = "no";
        settings.Manager = {
          RebootWatchdogSec = "20s";
          RuntimeWatchdogSec = "30s";
        };
        user = {
          slices.session.sliceConfig = {
            MemoryLow = "512M";
            CPUWeight = 1000;
          };
          services = {
            niri.serviceConfig = {
              MemoryLow = "256M";
              MemorySwapMax = "0";
              CPUWeight = 1000;
              ManagedOOMPreference = "avoid";
            };
            noctalia.serviceConfig = {
              Slice = "session.slice";
              MemoryLow = "128M";
              MemorySwapMax = "0";
              CPUWeight = 500;
              ManagedOOMPreference = "avoid";
            };
            pipewire.serviceConfig = {
              MemoryLow = "48M";
              MemorySwapMax = "0";
              CPUWeight = 1000;
              ManagedOOMPreference = "avoid";
            };
            wireplumber.serviceConfig = {
              MemoryLow = "32M";
              MemorySwapMax = "0";
              CPUWeight = 500;
              ManagedOOMPreference = "avoid";
            };
            dbus-broker = {
              overrideStrategy = "asDropin";
              enableDefaultPath = false;
              serviceConfig = {
                MemoryLow = "32M";
                MemorySwapMax = "0";
                CPUWeight = 500;
                ManagedOOMPreference = "avoid";
              };
            };
          };
        };
      };
      environment.etc."iscsi/iscsid.conf".source =
        config.environment.etc."iscsi/iscsid.conf.fragment".source;
      fileSystems."/home/riro/Games/ntfs" = {
        device = "/dev/disk/by-uuid/3F45A9955497B07B";
        fsType = "ntfs3";
        noCheck = true;
        options = [
          "uid=1000"
          "gid=100"
          "umask=022"
          "_netdev"
          "nofail"
          "x-systemd.automount"
          "x-systemd.requires=iscsi.service"
          "x-systemd.after=iscsi.service"
          "x-systemd.requires-mounts-for=/home/riro/Games"
          "x-systemd.device-timeout=15s"
        ];
      };
      realm.observability.endpoints.syncthing.port = 8384;
      services = {
        openiscsi = {
          enable = true;
          enableAutoLoginOut = true;
          discoverPortal = "192.168.0.20:3260";
          name = "iqn.2005-10.org.nixos.ctl:initiator01";
          # /etc is a read-only overlay on this host, so keep the iSCSI DB under /var/lib/iscsi.
          package = pkgs.openiscsi.overrideAttrs (old: {
            mesonFlags = map (
              f: if lib.hasPrefix "-Ddbroot=" f then "-Ddbroot=/var/lib/iscsi" else f
            ) old.mesonFlags;
          });
        };
        scx-loader.config = {
          default_sched = lib.mkForce "scx_flash";
          default_mode = lib.mkForce "LowLatency";
        };
        earlyoom = {
          freeMemThreshold = lib.mkForce 5;
          freeSwapThreshold = lib.mkForce 25;
          extraArgs = lib.mkForce [
            "--avoid"
            "(niri|noctalia|pipewire|wireplumber|dbus-broker|Xwayland|xwayland|fcitx5|scx_|sshd|bird|systemd)"
          ];
        };
        # Allow VIA to configure the FK680Pro over Raw HID.
        udev.extraRules = ''
          SUBSYSTEM=="hidraw", KERNEL=="hidraw*", ATTRS{idVendor}=="feed", ATTRS{idProduct}=="6060", MODE="0660", GROUP="users", TAG+="uaccess"
        '';
        # Did you read the comment?
        blueman.enable = true;
        syncthing = {
          enable = true;
          openDefaultPorts = true;
          inherit (config.identity) user;
          guiAddress = "127.0.0.1:8384";
        };
        smartd.notifications.systembus-notify.enable = true;
        metrics.enable = true;
        btrfs.autoScrub = {
          enable = true;
          interval = "weekly";
          fileSystems = [
            "/persist"
          ];
        };

        snapy.instances = [
          {
            name = "persist";
            source = "/persist";
            keep = "2day";
            timerConfig.onCalendar = "*:0/10";
          }
          {
            name = "var";
            source = "/var";
            keep = "7day";
            timerConfig.onCalendar = "daily";
          }
        ];
        sing-box.enable = true;
        gvfs.enable = false;
        alloy.enable = true;

        # AirDrop over awdl0 on the RTL8852CE. The card is in Owly's quirks
        # table but not marked tested, so allow_untested is required. Shared
        # mode needs the AP on channel 6, 44 or 149.
        owly = {
          enable = true;
          settings = {
            station = "wlan0";
            allow_untested = true;
          };
        };

        xserver.videoDrivers = [ "modesetting" ];
      };
      hardware = {
        block.scheduler."nvme[0-9]*" = "kyber";
        graphics = {
          enable = true;
          extraPackages = with pkgs; [
            vpl-gpu-rt
            intel-media-driver
          ];
        };
        bluetooth.enable = true; # enables support for Bluetooth
        bluetooth.powerOnBoot = true; # powers up the default Bluetooth controller on boot
        cpu.amd.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
      };

      nixpkgs = {
        hostPlatform = "x86_64-linux";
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
