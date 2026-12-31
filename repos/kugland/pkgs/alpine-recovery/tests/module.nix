# Checks that only evaluate: the generated disk tables and the NixOS module.
{
  pkgs,
  image,
  inputs,
}:
let
  inherit (pkgs) lib;

  # Tests as for lib.runTests: attributes named test*, with expr and expected.
  evalCheck =
    name: tests:
    let
      failures = lib.runTests tests;
    in
    if failures == [ ] then
      pkgs.runCommand "${name}-check" { } "touch $out"
    else
      throw "${name}: ${lib.generators.toPretty { } failures}";

  disks = import ../disks.nix { inherit lib; };

  # The configuration of a small host with the module and extra.
  host =
    extra:
    let
      base = {
        boot = {
          alpineRecovery = {
            enable = lib.mkDefault true;
            package = image;
          };
          loader.efi.efiSysMountPoint = "/efi";
        };
        fileSystems = {
          "/" = {
            device = lib.mkDefault "/dev/disk/by-uuid/R";
            fsType = lib.mkDefault "btrfs";
          };
          "/efi" = {
            device = "/dev/disk/by-partuuid/E";
            fsType = "vfat";
          };
        };
        system.stateVersion = "26.11";
      };
    in
    (pkgs.nixos [
      ../../../modules/alpine-recovery
      base
      extra
    ]).config;
  systemdBoot.boot.loader.systemd-boot.enable = true;
  lanzaboote = {
    imports = [ inputs.lanzaboote.nixosModules.lanzaboote ];
    boot.lanzaboote = {
      enable = true;
      pkiBundle = "/var/lib/sbctl";
    };
  };
  withSystemdBoot =
    extra:
    host {
      imports = [
        systemdBoot
        extra
      ];
    };
  tmpfsRoot.fileSystems = {
    "/" = {
      device = "tmpfs";
      fsType = "tmpfs";
    };
    "/nix" = {
      device = "/dev/disk/by-uuid/N";
      fsType = "ext4";
    };
  };

  ours = lib.filter (lib.hasInfix "boot.alpineRecovery");
  failedAssertions =
    config: ours (map (a: a.message) (lib.filter (a: !a.assertion) config.assertions));
  warnings = config: ours config.warnings;
  installCommands = config: config.boot.loader.systemd-boot.extraInstallCommands;
  keepsPackages = config: lib.elem image.apks config.system.extraDependencies;
in
{
  alpine-recovery-disks =
    let
      devices = {
        "/dev/disk/by-uuid/X" = "/dev/disk/by-uuid/X";
        "/dev/disk/by-partlabel/disk-main-root" = "/dev/disk/by-partlabel/disk-main-root";
        "/dev/mapper/root" = "/dev/mapper/root";
        "/dev/sda1" = "/dev/sda1";
        "UUID=X" = "/dev/disk/by-uuid/X";
        "PARTUUID=X" = "/dev/disk/by-partuuid/X";
        "LABEL=X" = "/dev/disk/by-label/X";
        "PARTLABEL=X" = "/dev/disk/by-partlabel/X";
        # Nothing in the image makes these, or they are not disks.
        "/dev/disk/by-id/X" = null;
        "/dev/disk/by-path/X" = null;
        "/dev/vg/root" = null;
        "/persist/home" = null;
        "tmpfs" = null;
        "rpool/root" = null;
        "/swapfile" = null;
        # The shell scripts split at spaces and know no escapes.
        "/dev/disk/by-partlabel/EFI\\x20System" = null;
        "/dev/disk/by-label/a b" = null;
      };

      fs = mountPoint: device: fsType: options: {
        inherit
          mountPoint
          device
          fsType
          options
          ;
      };
      swap = device: enable: {
        inherit device;
        randomEncryption = { inherit enable; };
      };
      table = {
        fileSystems = [
          (fs "/" "/dev/disk/by-uuid/R" "btrfs" [
            "subvol=@root"
            "x-systemd.automount"
            "nofail"
          ])
          (fs "/efi" "PARTUUID=E" "vfat" [ "defaults" ])
          (fs "/home" "/persist/home" "none" [ "bind" ])
          (fs "/tmp" "tmpfs" "tmpfs" [ "defaults" ])
          (fs "/windows" "/dev/sdb1" "ntfs3" [ ])
          (fs "/with space" "/dev/sdb2" "ext4" [ ])
        ];
        swapDevices = [
          (swap "/dev/mapper/swap" false)
          (swap "/dev/sdb3" true)
          (swap "/swapfile" false)
        ];
      };
      root = "/dev/disk/by-uuid/R / btrfs subvol=@root 0 0\n";
      esp = "/dev/disk/by-partuuid/E /efi vfat defaults 0 0\n";
      windows = "/dev/sdb1 /windows ntfs3 defaults 0 0\n";
      swapLine = "/dev/mapper/swap none swap defaults 0 0\n";
    in
    evalCheck "alpine-recovery-disks" {
      testDevices = {
        expr = lib.mapAttrs (device: _: disks.normalizeDevice device) devices;
        expected = devices;
      };
      testNoDevice = {
        expr = disks.normalizeDevice null;
        expected = null;
      };
      testFstab = {
        expr = disks.mkFstab table;
        expected = root + esp + swapLine;
      };
      testFstabExtraTypes = {
        expr = disks.mkFstab (table // { extraTypes = [ "ntfs3" ]; });
        expected = root + esp + windows + swapLine;
      };
      testCrypttab = {
        expr = disks.mkCrypttab {
          home.device = "UUID=H";
          other.device = "/dev/disk/by-id/X";
          root.device = "/dev/disk/by-partuuid/R";
        };
        expected = ''
          home /dev/disk/by-uuid/H none luks
          root /dev/disk/by-partuuid/R none luks
        '';
      };
    };

  alpine-recovery-module =
    let
      plain = withSystemdBoot { };
      signed = host lanzaboote;
      unused = withSystemdBoot { imports = [ inputs.lanzaboote.nixosModules.lanzaboote ]; };
      diskless = withSystemdBoot tmpfsRoot;
      byId = withSystemdBoot { boot.initrd.luks.devices.root.device = "/dev/disk/by-id/X"; };
      custom = withSystemdBoot {
        imports = [ tmpfsRoot ];
        boot.alpineRecovery.fstab = "custom";
      };
      german = withSystemdBoot {
        console = {
          keyMap = "de";
          font = null;
        };
      };
      disabled = withSystemdBoot { boot.alpineRecovery.enable = false; };

      unsupportedRoots = [
        {
          device = "/dev/md0";
          fsType = "btrfs";
        }
        {
          device = "/dev/md/root";
          fsType = "btrfs";
        }
        {
          device = "rpool/root";
          fsType = "zfs";
        }
        {
          device = "/dev/sda2:/dev/sdb2";
          fsType = "bcachefs";
        }
      ];
      reasons = {
        btrfs = "it seems to be on RAID, which the image does not support";
        zfs = "the image has no ZFS support";
        bcachefs = "the image has no driver for bcachefs";
      };

      # The same for every host with plain systemd-boot.
      unsigned = config: {
        expr = {
          assertions = failedAssertions config;
          signing = config.boot.alpineRecovery.signing.enable;
          installs = lib.hasInfix "alpine-recovery-install" (installCommands config);
          esp = lib.hasInfix "alpine-recovery.efi /efi;" (installCommands config);
        };
        expected = {
          assertions = [ ];
          signing = false;
          installs = true;
          esp = true;
        };
      };
      checked = evalCheck "alpine-recovery-module" {
        testSystemdBoot = unsigned plain;
        testLanzabooteDisabled = unsigned unused;
        testLanzaboote = {
          expr = {
            assertions = failedAssertions signed;
            inherit (signed.boot.alpineRecovery) signing;
            commands = installCommands signed;
          };
          expected = {
            assertions = [ ];
            signing = {
              enable = true;
              keyFile = "/var/lib/sbctl/keys/db/db.key";
              certFile = "/var/lib/sbctl/keys/db/db.pem";
            };
            commands = "";
          };
        };
        testNoBootLoader = {
          expr = failedAssertions (host { });
          expected = [ "boot.alpineRecovery needs boot.lanzaboote or boot.loader.systemd-boot." ];
        };
        testSigningWithoutKeys = {
          expr = failedAssertions (withSystemdBoot {
            boot.alpineRecovery.signing.enable = true;
          });
          expected = [ "boot.alpineRecovery.signing needs both keyFile and certFile." ];
        };
        testConsole = {
          expr = { inherit (german.boot.alpineRecovery) keymap font; };
          expected = {
            keymap = "de";
            font = null;
          };
        };
        # The layout of a host that does not set one says nothing about its keymap.
        testXkbUnset = {
          expr = german.boot.alpineRecovery.xkb.layout;
          expected = null;
        };
        testXkb = {
          expr =
            let
              inherit
                ((withSystemdBoot {
                  imports = [ ../../../modules/abnt2ext ];
                  i18n.abnt2ext = {
                    enable = true;
                    defaultLayout = true;
                    capsLockAsControl = true;
                  };
                }).boot.alpineRecovery
                )
                xkb
                ;
            in
            xkb // { extraLayouts = lib.mapAttrs (_: layout: layout.symbolsFile) xkb.extraLayouts; };
          expected = {
            layout = "abnt2ext";
            model = "pc104";
            variant = "";
            options = "caps:ctrl_modifier";
            extraLayouts.abnt2ext = "${pkgs.callPackage ../../abnt2ext { }}/share/X11/xkb/symbols/abnt2ext";
          };
        };
        # Built from the default, as in the example of the option.
        testHelpText = {
          expr =
            let
              custom = withSystemdBoot (
                { options, ... }: {
                  boot.alpineRecovery.helpText = options.boot.alpineRecovery.helpText.default + "More.\n";
                }
              );
              initrd =
                config: builtins.unsafeDiscardStringContext config.boot.alpineRecovery.image.initrd.drvPath;
            in
            {
              text = custom.boot.alpineRecovery.helpText;
              reachesImage = initrd custom != initrd plain;
            };
          expected = {
            text = plain.boot.alpineRecovery.helpText + "More.\n";
            reachesImage = true;
          };
        };
        # On by default if the host itself is set up for Wi-Fi.
        testWifi = {
          expr =
            map
              (
                extra:
                let
                  inherit ((withSystemdBoot extra).boot.alpineRecovery) wifi helpText;
                in
                {
                  inherit (wifi) enable;
                  help = lib.hasInfix "wifi-up" helpText;
                }
              )
              [
                { }
                { networking.wireless.enable = true; }
                { networking.wireless.iwd.enable = true; }
                { networking.networkmanager.enable = true; }
                {
                  networking.networkmanager = {
                    enable = true;
                    wifi.backend = "iwd";
                  };
                }
                {
                  networking.networkmanager.enable = true;
                  boot.alpineRecovery.wifi.enable = false;
                }
                { boot.alpineRecovery.wifi.enable = true; }
              ];
          expected =
            map
              (enable: {
                inherit enable;
                help = enable;
              })
              [
                false
                true
                true
                true
                true
                false
                true
              ];
        };
        testWifiReachesImage = {
          expr =
            let
              rootfs =
                enable:
                (withSystemdBoot { boot.alpineRecovery.wifi = { inherit enable; }; })
                .boot.alpineRecovery.image.rootfs.drvPath;
            in
            rootfs true == image.rootfs.drvPath && rootfs false != image.rootfs.drvPath;
          expected = true;
        };
        # The image to try in a VM is the one that gets installed.
        testImage = {
          expr =
            let
              drv = config: builtins.unsafeDiscardStringContext config.boot.alpineRecovery.image.drvPath;
            in
            {
              installed = lib.hasAttr (drv german) (builtins.getContext (installCommands german));
              generic = drv german == drv plain;
            };
          expected = {
            installed = true;
            generic = false;
          };
        };
        testMicrocode = {
          expr = (withSystemdBoot { hardware.cpu.amd.updateMicrocode = true; }).boot.alpineRecovery.microcode;
          expected = {
            amd = true;
            intel = false;
          };
        };
        testDisks = {
          expr = {
            inherit (plain.boot.alpineRecovery) crypttab fstab;
            warnings = warnings plain;
          };
          expected = {
            crypttab = "";
            fstab = ''
              /dev/disk/by-uuid/R / btrfs defaults 0 0
              /dev/disk/by-partuuid/E /efi vfat defaults 0 0
            '';
            warnings = [ ];
          };
        };
        testTmpfsRoot = {
          expr = {
            inherit (diskless.boot.alpineRecovery) fstab;
            warnings = warnings diskless;
          };
          expected = {
            fstab = ''
              /dev/disk/by-partuuid/E /efi vfat defaults 0 0
              /dev/disk/by-uuid/N /nix ext4 defaults 0 0
            '';
            warnings = [
              "boot.alpineRecovery: nixos-mount will not work on this host, because the image cannot mount / (tmpfs from tmpfs): it is not on a disk that the image can find. Mount the disks by hand and use nixos-chroot."
            ];
          };
        };
        testLuksById = {
          expr = {
            inherit (byId.boot.alpineRecovery) crypttab;
            warnings = warnings byId;
          };
          expected = {
            crypttab = "";
            warnings = [
              "boot.alpineRecovery: nixos-unlock will not unlock root (/dev/disk/by-id/X): the image only finds disks by-uuid, by-partuuid, by-label or by-partlabel."
            ];
          };
        };
        testLostMounts = {
          expr = warnings (withSystemdBoot {
            fileSystems = {
              "/efi".device = lib.mkForce "/dev/disk/by-partlabel/EFI\\x20System";
              "/home" = {
                device = "/dev/disk/by-id/H";
                fsType = "ext4";
              };
              "/nix" = {
                device = "/dev/disk/by-uuid/N";
                fsType = "bcachefs";
              };
            };
            swapDevices = [ { device = "/dev/disk/by-id/S"; } ];
          });
          expected = [
            "boot.alpineRecovery: nixos-mount will not mount /efi (vfat from /dev/disk/by-partlabel/EFI\\x20System): the scripts in the image cannot handle spaces and backslashes."
            "boot.alpineRecovery: nixos-mount will not mount /home (ext4 from /dev/disk/by-id/H): the image only finds disks by-uuid, by-partuuid, by-label or by-partlabel."
            "boot.alpineRecovery: nixos-mount will not mount /nix (bcachefs from /dev/disk/by-uuid/N): the image has no driver for bcachefs."
            "boot.alpineRecovery: discard-hibernation will not find the swap /dev/disk/by-id/S: the image only finds disks by-uuid, by-partuuid, by-label or by-partlabel."
          ];
        };
        # Where mounting by hand cannot work either, the warning says so.
        testUnsupportedRoot = {
          expr = map (
            root:
            warnings (withSystemdBoot {
              fileSystems."/" = root;
            })
          ) unsupportedRoots;
          expected = map (root: [
            "boot.alpineRecovery: nixos-mount will not work on this host, because the image cannot mount / (${root.fsType} from ${root.device}): ${reasons.${root.fsType}}. As it is, you cannot mount the system by hand either."
          ]) unsupportedRoots;
        };
        testRootById = {
          expr = warnings (withSystemdBoot {
            fileSystems."/".device = "/dev/disk/by-id/R";
          });
          expected = [
            "boot.alpineRecovery: nixos-mount will not work on this host, because the image cannot mount / (btrfs from /dev/disk/by-id/R): the image only finds disks by-uuid, by-partuuid, by-label or by-partlabel. Mount the disks by hand and use nixos-chroot."
          ];
        };
        # The disk that matters here is the one with /nix.
        testTmpfsRootOnZfs = {
          expr = warnings (withSystemdBoot {
            imports = [ tmpfsRoot ];
            fileSystems."/nix" = lib.mkForce {
              device = "rpool/nix";
              fsType = "zfs";
            };
          });
          expected = [
            "boot.alpineRecovery: nixos-mount will not work on this host, because the image cannot mount / (tmpfs from tmpfs): it is not on a disk that the image can find. As it is, you cannot mount the system by hand either."
            "boot.alpineRecovery: nixos-mount will not mount /nix (zfs from rpool/nix): the image has no ZFS support."
          ];
        };
        testZfsHome = {
          expr = warnings (withSystemdBoot {
            fileSystems."/home" = {
              device = "rpool/home";
              fsType = "zfs";
            };
          });
          expected = [
            "boot.alpineRecovery: nixos-mount will not mount /home (zfs from rpool/home): the image has no ZFS support."
          ];
        };
        testLuksOnLvm = {
          expr = warnings (withSystemdBoot {
            boot.initrd.luks.devices.root.device = "/dev/vg/crypt";
          });
          expected = [
            "boot.alpineRecovery: nixos-unlock will not unlock root (/dev/vg/crypt): it seems to be on LVM, which only works by hand, after vgchange -ay."
          ];
        };
        testLvmRoot = {
          expr =
            map
              (
                device:
                warnings (withSystemdBoot {
                  fileSystems."/" = { inherit device; };
                })
              )
              [
                "/dev/mapper/vg-root"
                "/dev/vg/root"
              ];
          expected =
            map
              (device: [
                "boot.alpineRecovery: nixos-mount will not work on this host, because the image cannot mount / (btrfs from ${device}): it seems to be on LVM, which only works by hand, after vgchange -ay. Mount the disks by hand and use nixos-chroot."
              ])
              [
                "/dev/mapper/vg-root"
                "/dev/vg/root"
              ];
        };
        testZvolSwap = {
          expr = warnings (withSystemdBoot {
            swapDevices = [ { device = "/dev/zvol/rpool/swap"; } ];
          });
          expected = [
            "boot.alpineRecovery: discard-hibernation will not find the swap /dev/zvol/rpool/swap: the image has no ZFS support."
          ];
        };
        testXbootldr = {
          expr =
            (withSystemdBoot {
              boot.loader.systemd-boot.xbootldrMountPoint = "/boot";
              fileSystems."/boot" = {
                device = "/dev/disk/by-partuuid/B";
                fsType = "vfat";
              };
            }).boot.alpineRecovery.fstab;
          expected = ''
            /dev/disk/by-uuid/R / btrfs defaults 0 0
            /dev/disk/by-partuuid/B /boot vfat defaults 0 0
            /dev/disk/by-partuuid/E /efi vfat defaults 0 0
          '';
        };
        testUnknownMountPoint = {
          expr = warnings (withSystemdBoot {
            boot.alpineRecovery.extraMountPoints = [ "/dtaa" ];
          });
          expected = [ "boot.alpineRecovery: extraMountPoints has /dtaa, which is not in fileSystems." ];
        };
        # Nothing is wrong with these.
        testQuiet = {
          expr = warnings (withSystemdBoot {
            boot.initrd.luks.devices.root.device = "/dev/disk/by-uuid/L";
            fileSystems = {
              "/".device = "/dev/mapper/root";
              "/home" = {
                device = "/persist/home";
                fsType = "none";
                options = [ "bind" ];
              };
            };
            fileSystems."/var/log" = {
              device = "server:/log";
              fsType = "nfs";
            };
            swapDevices = [
              { device = "/swapfile"; }
              {
                device = "/dev/disk/by-id/S";
                randomEncryption.enable = true;
              }
            ];
          });
          expected = [ ];
        };
        # A path literal is copied to the store, so that it cannot go missing.
        testCertificatePath = {
          expr = lib.hasAttr (builtins.unsafeDiscardStringContext "${./module.nix}") (
            builtins.getContext (
              installCommands (withSystemdBoot {
                boot.alpineRecovery.signing = {
                  enable = true;
                  keyFile = "/var/lib/key";
                  certFile = ./module.nix;
                };
              })
            )
          );
          expected = true;
        };
        testCustomFstab = {
          expr = {
            inherit (custom.boot.alpineRecovery) fstab;
            warnings = warnings custom;
          };
          expected = {
            fstab = "custom";
            warnings = [ ];
          };
        };
        testKeepPackages = {
          expr = map keepsPackages [
            plain
            (withSystemdBoot { boot.alpineRecovery.keepPackages = false; })
            disabled
          ];
          expected = [
            true
            false
            false
          ];
        };
        testDisabled = {
          expr = installCommands disabled;
          expected = "";
        };
      };
    in
    # The key stays where it is; only its path is in the store.
    pkgs.runCommand "alpine-recovery-module-check" { inherit checked; } ''
      hook=${signed.boot.loader.external.installHook}
      grep -q ' /var/lib/sbctl/keys/db/db.key ' $hook
      if grep -q '/nix/store/[^ ]*db.key' $hook; then exit 1; fi
      touch $out
    '';
}
