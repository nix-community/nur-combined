# Checks the module by evaluating the configurations of small hosts.
{
  pkgs,
  inputs,
}:
let
  inherit (pkgs) lib;

  host =
    extra:
    (pkgs.nixos [
      ../.
      {
        boot = {
          alpineRecovery.enable = lib.mkDefault true;
          loader.efi.efiSysMountPoint = "/efi";
        };
        fileSystems = {
          "/" = {
            device = lib.mkDefault "/dev/disk/by-uuid/R";
            fsType = "btrfs";
          };
          "/efi" = {
            device = "PARTUUID=E";
            fsType = "vfat";
          };
        };
        system.stateVersion = "26.11";
      }
      extra
    ]).config;
  withSystemdBoot =
    extra:
    host {
      imports = [ extra ];
      boot.loader.systemd-boot.enable = true;
    };
  lanzabooteModule = inputs.lanzaboote.nixosModules.lanzaboote;

  plain = withSystemdBoot { };
  signed = host {
    imports = [ lanzabooteModule ];
    boot.lanzaboote = {
      enable = true;
      pkiBundle = "/var/lib/sbctl";
    };
  };
  disabled = withSystemdBoot { boot.alpineRecovery.enable = false; };

  # All that the disk data can have, what it leaves out, and every kind of disk
  # that the image cannot use.
  manyDisks = withSystemdBoot {
    boot = {
      alpineRecovery = {
        extraKernelModules = [ "ntfs3" ];
        extraMountPoints = [
          "/home"
          "/tank"
          "/windows"
        ];
      };
      initrd.luks.devices = {
        root.device = "UUID=L";
        swap.device = "PARTLABEL=my swap";
        other.device = "/dev/disk/by-id/X";
      };
      loader.systemd-boot.xbootldrMountPoint = "/boot";
    };
    fileSystems = {
      "/" = {
        device = "/dev/mapper/root";
        options = [
          "subvol=@"
          "auto"
          "nofail"
          "x-systemd.automount"
          "X-mount.mkdir"
        ];
      };
      "/boot" = {
        device = "LABEL=B";
        fsType = "vfat";
        options = [ "umask=0077" ];
      };
      "/home" = {
        device = "/nix/home";
        fsType = "none";
        options = [ "bind" ];
      };
      "/nix" = {
        device = "/dev/sda1";
        fsType = "ext4";
      };
      # Neither needed for boot nor in extraMountPoints.
      "/srv" = {
        device = "/dev/sda2";
        fsType = "ext4";
      };
      "/tank" = {
        device = "/dev/disk/by-uuid/T";
        fsType = "zfs";
      };
      "/var" = {
        device = "/dev/mapper/vg-var";
        fsType = "ext4";
      };
      "/var/lib" = {
        device = "/dev/vg/lib";
        fsType = "ext4";
      };
      "/var/log" = {
        device = "tmpfs";
        fsType = "tmpfs";
      };
      "/windows" = {
        device = "/dev/sda3";
        fsType = "ntfs3";
      };
    };
    swapDevices = [
      { device = "/dev/mapper/swap"; }
      { device = "/swapfile"; }
      {
        device = "/dev/disk/by-partuuid/S";
        randomEncryption.enable = true;
      }
    ];
  };

  homeDisk = {
    device = "/dev/disk/by-uuid/H";
    fsType = "ext4";
  };

  imageOf = config: config.boot.alpineRecovery.image;
  imagePath = config: builtins.unsafeDiscardStringContext (imageOf config).outPath;
  installCommands = config: config.boot.loader.systemd-boot.extraInstallCommands;
  keepsPackages = config: lib.elem (imageOf plain).apks config.system.extraDependencies;
  failedAssertions =
    config:
    lib.filter (lib.hasInfix "boot.alpineRecovery") (
      map (a: a.message) (lib.filter (a: !a.assertion) config.assertions)
    );

  diskWarnings = config: lib.filter (lib.hasPrefix "boot.alpineRecovery") config.warnings;

  installsUnsigned = config: {
    expr = {
      assertions = failedAssertions config;
      # With a key, more arguments would follow.
      installs = lib.hasInfix "${imagePath config}/alpine-recovery.efi /efi;" (installCommands config);
    };
    expected = {
      assertions = [ ];
      installs = true;
    };
  };

  failures = lib.runTests {
    testSystemdBoot = installsUnsigned plain;
    testLanzabooteOff = installsUnsigned (withSystemdBoot {
      imports = [ lanzabooteModule ];
    });
    # Its hook is checked below.
    testLanzaboote = {
      expr = {
        assertions = failedAssertions signed;
        commands = installCommands signed;
      };
      expected = {
        assertions = [ ];
        commands = "";
      };
    };
    testNoBootLoader = {
      expr = failedAssertions (host { });
      expected = [ "boot.alpineRecovery needs boot.lanzaboote or boot.loader.systemd-boot." ];
    };
    testDisabled = {
      expr = installCommands disabled;
      expected = "";
    };

    testDisks = {
      expr = (imageOf manyDisks).disks;
      expected = {
        luks = {
          root = "/dev/disk/by-uuid/L";
          swap = "/dev/disk/by-partlabel/my\\x20swap";
          other = "/dev/disk/by-id/X";
        };
        mounts = [
          {
            mountPoint = "/";
            device = "/dev/mapper/root";
            fsType = "btrfs";
            options = [ "subvol=@" ];
          }
          {
            mountPoint = "/boot";
            device = "/dev/disk/by-label/B";
            fsType = "vfat";
            options = [ "umask=0077" ];
          }
          {
            mountPoint = "/efi";
            device = "/dev/disk/by-partuuid/E";
            fsType = "vfat";
            options = [ "defaults" ];
          }
          {
            mountPoint = "/home";
            device = "/nix/home";
            fsType = "none";
            options = [ "bind" ];
          }
          {
            mountPoint = "/nix";
            device = "/dev/sda1";
            fsType = "ext4";
            options = [ ];
          }
          {
            mountPoint = "/tank";
            device = "/dev/disk/by-uuid/T";
            fsType = "zfs";
            options = [ "defaults" ];
          }
          {
            mountPoint = "/var";
            device = "/dev/mapper/vg-var";
            fsType = "ext4";
            options = [ ];
          }
          {
            mountPoint = "/var/lib";
            device = "/dev/vg/lib";
            fsType = "ext4";
            options = [ ];
          }
          {
            mountPoint = "/var/log";
            device = "tmpfs";
            fsType = "tmpfs";
            options = [ ];
          }
          {
            mountPoint = "/windows";
            device = "/dev/sda3";
            fsType = "ntfs3";
            options = [ "defaults" ];
          }
        ];
        swap = [
          "/dev/mapper/swap"
          "/swapfile"
        ];
      };
    };

    testUnusableDisks = {
      expr = map diskWarnings [
        plain
        manyDisks
      ];
      expected = [
        [ ]
        [
          (
            "boot.alpineRecovery: the image cannot use these, see the README: "
            + "/home (/nix/home), /tank (/dev/disk/by-uuid/T), /var (/dev/mapper/vg-var), "
            + "/var/lib (/dev/vg/lib), /var/log (tmpfs), swap (/swapfile), "
            + "LUKS volume other (/dev/disk/by-id/X)"
          )
        ]
      ];
    };
    testMountPoints = {
      expr = map (config: config.boot.alpineRecovery.extraMountPoints) [
        plain
        (withSystemdBoot { fileSystems."/home" = homeDisk; })
      ];
      expected = [
        [ ]
        [ "/home" ]
      ];
    };
    testUnknownMountPoints = {
      expr = failedAssertions (withSystemdBoot {
        boot.alpineRecovery.extraMountPoints = [
          "/home"
          "/hoem"
          "/home/"
        ];
        fileSystems."/home" = homeDisk;
      });
      expected = [
        "boot.alpineRecovery.extraMountPoints has names that are not in fileSystems: /hoem, /home/"
      ];
    };

    # The module does not undo what the package was given.
    testPackageOverride = {
      expr =
        let
          config = withSystemdBoot (
            { options, ... }:
            {
              boot.alpineRecovery.package = options.boot.alpineRecovery.package.default.override {
                keymap = "br";
                xkbLayout = "de";
              };
            }
          );
        in
        {
          inherit (imageOf config) keymap xkbLayout;
        };
      expected = {
        keymap = "br";
        xkbLayout = "de";
      };
    };
    testFont = {
      expr = (withSystemdBoot { console.font = "Lat2-Terminus16"; }).boot.alpineRecovery.font;
      expected = "Lat2-Terminus16";
    };
    testMicrocode = {
      expr = map (extra: map baseNameOf (imageOf (withSystemdBoot extra)).microcode) [
        { }
        { hardware.cpu.amd.updateMicrocode = true; }
      ];
      expected = [
        [ ]
        [ "amd-ucode.img" ]
      ];
    };
    testKeepPackages = {
      expr = map keepsPackages [
        plain
        disabled
      ];
      expected = [
        true
        false
      ];
    };
  };
in
if failures != [ ] then
  throw "alpine-recovery-module: ${lib.generators.toPretty { } failures}"
else
  # Only the path of the key may be in the store.
  pkgs.runCommand "alpine-recovery-module-check" { } ''
    hook=${signed.boot.loader.external.installHook}
    grep -F ' /var/lib/sbctl/keys/db/db.key /var/lib/sbctl/keys/db/db.pem;' $hook
    touch $out
  ''
