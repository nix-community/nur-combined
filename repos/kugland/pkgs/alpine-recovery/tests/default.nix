# Checks for the Alpine recovery image, exposed as flake checks.
{
  pkgs,
  inputs,
}:
let
  image = pkgs.callPackage ../. { };
  inherit (pkgs) lib;
  inherit (image) rootfs;
  # The same image with its shell on the serial port.
  testImage = image.override {
    consoles = [
      "tty1"
      "ttyS0"
    ];
    compressionLevel = 1;
    font = "Lat2-Terminus16";
    kernelParams = [
      "console=ttyS0"
      "fbcon=nodefer"
    ];
    extraInitCommands = ''
      touch /run/extra-init
      exit 1
    '';
    # Neither ends in a newline, like a table with a single line in quotes.
    crypttab = lib.concatStringsSep "\n" [
      "crypt-home /dev/disk/by-partlabel/${layout.HOME_PARTLABEL} none luks"
      "crypt-swap /dev/disk/by-partuuid/${layout.SWAP_PARTUUID} none luks"
    ];
    fstab = lib.concatStringsSep "\n" [
      "# Comments and blank lines are skipped."
      ""
      "/dev/disk/by-uuid/${layout.ROOT_FS_UUID} / ext4 noatime 0 0"
      "/dev/disk/by-partuuid/${layout.BOOT_PARTUUID} /boot vfat fmask=0077,dmask=0077 0 0"
      "/dev/mapper/crypt-swap none swap defaults 0 0"
      "/dev/disk/by-uuid/${layout.HOME_FS_UUID} /home btrfs compress=zstd,noatime 0 0"
    ];
  };
  # Created by mount.py, except for the root, which is nixosDisk.
  layout = {
    ROOT_FS_UUID = "55555555-5555-4555-8555-555555555555";
    BOOT_PARTUUID = "11111111-1111-4111-8111-111111111111";
    # Named the way disko does.
    HOME_PARTLABEL = "disk-main-home";
    SWAP_PARTUUID = "33333333-3333-4333-8333-333333333333";
    HOME_FS_UUID = "44444444-4444-4444-8444-444444444444";
  };
  firmware = pkgs.OVMFFull.fd;

  driver = pkgs.linkFarm "alpine-recovery-test-driver" { "vm.py" = ./vm.py; };

  # Just enough of a NixOS installation for nixos-chroot.
  nixosDisk =
    let
      bash = "${pkgs.pkgsStatic.bash}/bin/bash";
      busybox = "${pkgs.pkgsStatic.busybox}/bin/busybox";
      activate = pkgs.writeText "activate" ''
        #!/nix/store/system/sw/bin/bash
        echo /nix/store/kmod/bin/modprobe > /proc/sys/kernel/modprobe
        test ! -e /fail-activation || exit 1
        : > /activated
      '';
    in
    pkgs.runCommand "fake-nixos.img" { nativeBuildInputs = [ pkgs.e2fsprogs ]; } ''
      mkdir -p root/{dev,proc,sys,run,etc} root/nix/var/nix/profiles root/nix/store/system/sw/bin
      ln -s /nix/store/system root/nix/var/nix/profiles/system-1-link
      ln -s system-1-link root/nix/var/nix/profiles/system
      # The same chain of links as on a real system.
      mkdir root/nix/store/system/etc
      ln -s /nix/store/system/etc root/etc/static
      ln -s /etc/static/resolv.conf root/etc/resolv.conf
      ln -s /run/systemd/resolve/stub-resolv.conf root/nix/store/system/etc/resolv.conf
      install -m 755 ${activate} root/nix/store/system/activate
      install -m 755 ${bash} ${busybox} root/nix/store/system/sw/bin/
      ln -s busybox root/nix/store/system/sw/bin/cat
      cp ${pkgs.pkgsStatic.coreutils}/bin/coreutils root/nix/store/system/sw/bin/
      ln -s coreutils root/nix/store/system/sw/bin/readlink
      mke2fs -q -t ext4 -U ${layout.ROOT_FS_UUID} -d root $out 64M
    '';

  vmCheck =
    name: script: attrs:
    pkgs.runCommand "${name}-check"
      (
        {
          nativeBuildInputs = with pkgs; [
            (python3.withPackages (p: [ p.pexpect ]))
            cpio
            dosfstools
            exfatprogs
            f2fs-tools
            mtools
            ntfs3g
            openssl
            python3Packages.virt-firmware
            qemu_kvm
            sbsigntool
            xfsprogs
          ];
          requiredSystemFeatures = [ "kvm" ];
          PYTHONPATH = driver;
          PYTHONDONTWRITEBYTECODE = "1";
          IMAGE = "${testImage}/alpine-recovery.efi";
          OVMF_CODE = firmware.firmware;
          OVMF_VARS = firmware.variables;
        }
        // attrs
      )
      ''
        python3 ${script}
        touch $out
      '';

  install = pkgs.callPackage ../install.nix { };
in
import ./options.nix { inherit pkgs image; }
// import ./module.nix { inherit pkgs image inputs; }
// import ./systemd-boot.nix { inherit pkgs image; }
// {
  alpine-recovery-boot = vmCheck "alpine-recovery-boot" ./boot.py {
    # Compressed like the image that is installed.
    IMAGE = "${
      testImage.override {
        inherit (image) compressionLevel;
        # A dead key and a character that the kernel's own table does not have.
        keymap = pkgs.writeText "dead-breve.map" ''
          include "${pkgs.kbd}/share/keymaps/i386/qwerty/us.map.gz"
          keycode 26 = dead_kbreve
          compose 'U' 'a' to U+0103
        '';
      }
    }/alpine-recovery.efi";
  };
  alpine-recovery-init-syntax = vmCheck "alpine-recovery-init-syntax" ./init-syntax.py {
    IMAGE = "${
      testImage.override {
        font = null;
        extraInitCommands = "if then";
      }
    }/alpine-recovery.efi";
  };
  alpine-recovery-filesystems = vmCheck "alpine-recovery-filesystems" ./filesystems.py { };
  alpine-recovery-luks = vmCheck "alpine-recovery-luks" ./luks.py { };
  alpine-recovery-network = vmCheck "alpine-recovery-network" ./network.py { };
  alpine-recovery-offline = vmCheck "alpine-recovery-offline" ./offline.py { };
  alpine-recovery-wifi = vmCheck "alpine-recovery-wifi" ./wifi.py {
    IMAGE = "${
      testImage.override {
        extraKernelModules = [ "mac80211_hwsim" ];
        extraPackages = [
          "dnsmasq"
          "iw"
        ];
      }
    }/alpine-recovery.efi";
  };
  alpine-recovery-no-dhcp = vmCheck "alpine-recovery-no-dhcp" ./no-dhcp.py { };
  alpine-recovery-apk = vmCheck "alpine-recovery-apk" ./apk.py {
    APKS = image.apks;
    BRANCH = image.apks.branch;
    GPM = "${pkgs.pkgsStatic.gpm}/bin/gpm";
  };
  alpine-recovery-chroot = vmCheck "alpine-recovery-chroot" ./chroot.py { NIXOS_DISK = nixosDisk; };
  alpine-recovery-mount = vmCheck "alpine-recovery-mount" ./mount.py (
    layout // { NIXOS_DISK = nixosDisk; }
  );

  alpine-recovery-secureboot = vmCheck "alpine-recovery-secureboot" ./secureboot.py {
    INSTALLER = pkgs.lib.getExe install.installer;
  };

  alpine-recovery-unsigned-initrd = vmCheck "alpine-recovery-unsigned-initrd" ./unsigned-initrd.py {
    SYSTEMD_BOOT = "${pkgs.systemd}/lib/systemd/boot/efi/systemd-bootx64.efi";
  };

  alpine-recovery-install =
    let
      efi = "${pkgs.systemd}/lib/systemd/boot/efi";
      lzbt =
        status:
        pkgs.writeShellScript "lzbt" ''
          echo "$@" > lzbt-args
          exit ${toString status}
        '';
      hook =
        args:
        install.mkHook (
          {
            lzbtHook = lzbt 0;
            image = "${efi}/systemd-bootx64.efi";
            key = "one.key";
            cert = "one.pem";
            esp = "hook-esp";
          }
          // args
        );
    in
    pkgs.runCommand "alpine-recovery-install-check"
      {
        nativeBuildInputs = with pkgs; [
          openssl
          sbsigntool
        ];
        INSTALLER = pkgs.lib.getExe install.installer;
        # Small stand-ins; the installer does not care what it signs.
        IMAGE_A = "${efi}/systemd-bootx64.efi";
        IMAGE_B = "${efi}/linuxx64.efi.stub";
        HOOK_OK = hook { };
        HOOK_BAD_KEY = hook { key = "missing.key"; };
        HOOK_LZBT_FAILS = hook { lzbtHook = lzbt 3; };
        # systemd-boot runs the command in a script like this one.
        COMMAND_BAD_KEY = pkgs.writeShellScript "strict" ''
          set -euo pipefail
          ${install.mkInstallCommand {
            image = "${efi}/systemd-bootx64.efi";
            esp = "hook-esp";
            key = "missing.key";
            cert = "one.pem";
          }}
          echo "still running"
        '';
      }
      ''
        source ${./install.sh}
        touch $out
      '';

  alpine-recovery-image =
    pkgs.runCommand "alpine-recovery-image-check"
      {
        nativeBuildInputs = [ pkgs.binutils ];
      }
      ''
        efi=${image}/alpine-recovery.efi
        fail() { echo "FAIL: $*" >&2; exit 1; }
        objcopy -O binary --dump-section .osrel=osrel --dump-section .cmdline=cmdline $efi /dev/null
        grep -qx 'ID=zz-alpine-recovery' osrel || fail "ID"
        grep -qx 'PRETTY_NAME="Alpine Recovery 3.25.1"' osrel || fail "PRETTY_NAME"
        [ "$(tr -d '\0\n' < cmdline)" = "quiet fbcon=nodefer" ] || fail "cmdline"
        size=$(stat -c %s $efi)
        echo "image size: $size"
        [ "$size" -le 150000000 ] || fail "image is too large"
        touch $out
      '';

  alpine-recovery-rootfs =
    pkgs.runCommand "alpine-recovery-rootfs-check"
      {
        nativeBuildInputs = [ pkgs.kmod ];
      }
      ''
        root=${rootfs}/root
        fail() { echo "FAIL: $*" >&2; exit 1; }

        for f in bin/busybox bin/kmod sbin/cryptsetup usr/bin/ssh; do
          test -x "$root/$f" || fail "$f is not executable"
        done
        for t in mdev loadkmap init modprobe chroot mount cryptsetup btrfs mkfs.ext4 \
          mkfs.vfat parted sfdisk cfdisk efibootmgr dhcpcd nano rsync resize2fs; do
          find "$root" -path "*bin/$t" | grep -q . || fail "missing tool $t"
        done
        test -f "$root/lib/firmware/rtl_nic/rtl8156b-2.fw" || fail "missing firmware"
        grep -q '^root:' "$root/etc/passwd" || fail "no root user"

        version=$(ls "$root/lib/modules")
        for m in btrfs ext4 vfat exfat dm-crypt nvme uas e1000e r8152 i915 nouveau fuse kvm-intel mousedev evdev \
        ata_piix vmd sdhci-pci mmc_block virtio_scsi \
        r8169 igc igb e1000 tg3 atlantic alx atl1c sky2 forcedeth \
        psmouse i2c-hid-acpi hid-multitouch xfs f2fs ntfs kvm-amd; do
          modprobe -d "$root" -S "$version" --show-depends "$m" || fail "module $m"
        done
        test -z "$(find "$root" -name '*.ko.gz')" || fail "compressed modules left"
        test -s ${rootfs}/vmlinuz || fail "no kernel"
        touch $out
      '';
}
