# Checks that build the image and boot it, exposed as flake checks.
{ pkgs }:
let
  inherit (pkgs) lib;
  inherit (import ./vm.nix { inherit pkgs; }) image testImage vmCheck;

  # The disks of the machine in mount.py.
  layout = {
    ROOT_FS_UUID = "55555555-5555-4555-8555-555555555555";
    BOOT_PARTUUID = "11111111-1111-4111-8111-111111111111";
    HOME_PARTLABEL = "NixOS home";
    SWAP_PARTUUID = "33333333-3333-4333-8333-333333333333";
    HOME_FS_UUID = "44444444-4444-4444-8444-444444444444";
  };
  nixosDisk = import ./nixos-disk.nix {
    inherit pkgs;
    uuid = layout.ROOT_FS_UUID;
  };

  fontFile = pkgs.runCommand "font.psfu" { } ''
    zcat ${pkgs.kbd}/share/consolefonts/LatArCyrHeb-16.psfu.gz > $out
  '';
  fakeFirmware = pkgs.runCommand "fake-firmware" { } ''
    mkdir -p $out/lib/firmware/vendor
    cd $out/lib/firmware/vendor
    echo one > a.bin
    ln -s a.bin b.bin
    echo no > other.fw
  '';
  # An early initrd, like the ones in nixpkgs.
  fakeMicrocode =
    vendor:
    pkgs.runCommand "fake-microcode-${vendor}" { nativeBuildInputs = [ pkgs.cpio ]; } ''
      mkdir -p kernel/x86/microcode
      echo ${vendor} > kernel/x86/microcode/${vendor}.bin
      find kernel | cpio -o -H newc --quiet > $out
    '';
in
{
  alpine-recovery-boot = vmCheck ./boot.py {
    image = testImage.override {
      # As in the image that is installed.
      inherit (image) compressionLevel;
      keymap = "br";
      font = "Lat2-Terminus16";
      # The second line is a syntax error.
      extraInitCommands = ''
        touch /run/extra-init
        if then
      '';
    };
  };

  alpine-recovery-disks = vmCheck ./disks.py {
    tools = with pkgs; [
      exfatprogs
      f2fs-tools
      ntfs3g
      xfsprogs
    ];
  };

  alpine-recovery-network = vmCheck ./network.py { };

  alpine-recovery-mount = vmCheck ./mount.py (
    layout
    // {
      NIXOS_DISK = nixosDisk;
      image = testImage.override {
        disks = {
          luks = {
            crypt-home = "/dev/disk/by-partlabel/NixOS\\x20home";
            crypt-swap = "/dev/disk/by-partuuid/${layout.SWAP_PARTUUID}";
          };
          mounts = [
            {
              mountPoint = "/";
              device = "/dev/disk/by-uuid/${layout.ROOT_FS_UUID}";
              fsType = "ext4";
              options = [ ];
            }
            {
              mountPoint = "/boot";
              device = "/dev/disk/by-partuuid/${layout.BOOT_PARTUUID}";
              fsType = "vfat";
              options = [
                "fmask=0077"
                "dmask=0077"
              ];
            }
            {
              mountPoint = "/my files";
              device = "/dev/disk/by-uuid/${layout.HOME_FS_UUID}";
              fsType = "btrfs";
              options = [ "compress=zstd" ];
            }
          ];
          swap = [ "/dev/mapper/crypt-swap" ];
        };
      };
    }
  );

  alpine-recovery-chroot = vmCheck ./chroot.py { NIXOS_DISK = nixosDisk; };

  alpine-recovery-apk = vmCheck ./apk.py {
    APKS = image.apks;
    BRANCH = image.apks.branch;
    GPM = "${pkgs.pkgsStatic.gpm}/bin/gpm";
  };

  alpine-recovery-wifi = vmCheck ./wifi.py {
    image = testImage.override {
      extraKernelModules = [ "mac80211_hwsim" ];
      extraPackages = [
        "dnsmasq"
        "iw"
      ];
    };
  };

  alpine-recovery-contents = pkgs.runCommand "alpine-recovery-contents-check" {
    nativeBuildInputs = with pkgs; [
      binutils
      cpio
      kmod
      zstd
    ];
    inherit fontFile;
    image = image.override {
      compressionLevel = 1;
      extraPackages = [ "tmux" ];
      extraKernelModules = [ "raid1" ];
      extraFirmware = [ "vendor/*.bin" ];
      linux-firmware = fakeFirmware;
      font = fontFile;
      xkbLayout = "br";
      microcode = map fakeMicrocode [
        "GenuineIntel"
        "AuthenticAMD"
      ];
    };
  } "source ${./contents.sh}";

  # Each of these has to fail the build, with its message in the log.
  alpine-recovery-unknown-names =
    let
      failures = {
        "nosuchpkg (no such package)" = (image.override { extraPackages = [ "nosuchpkg" ]; }).rootfs;
        "unknown kernel module: nosuchmod" =
          (image.override { extraKernelModules = [ "nosuchmod" ]; }).rootfs;
        "no firmware matches: nope/*" =
          (image.override {
            extraFirmware = [ "nope/*" ];
            linux-firmware = fakeFirmware;
          }).rootfs;
        "font not found: nosuchfont" = (image.override { font = "nosuchfont"; }).etc.entries."font.psf";
        "keymap not found: nosuchkeymap" =
          (image.override { keymap = "nosuchkeymap"; }).etc.entries."keymap.bmap";
      };
      expectFailure = message: drv: ''
        grep -F -- ${lib.escapeShellArg message} ${pkgs.testers.testBuildFailure drv}/testBuildFailure.log
      '';
    in
    pkgs.runCommand "alpine-recovery-unknown-names-check" { } ''
      ${lib.concatStrings (lib.mapAttrsToList expectFailure failures)}
      touch $out
    '';
}
