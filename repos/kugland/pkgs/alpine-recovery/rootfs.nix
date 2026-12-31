# Alpine userland plus a trimmed set of kernel modules, unpacked unprivileged.
{
  lib,
  runCommand,
  apk-tools,
  kmod,
  libarchive,
  zstd,
  apks,
  extraPackages ? [ ],
  extraKernelModules ? [ ],
  extraFirmware ? [ ],
  linux-firmware,
  wireless-regdb,
  mirror,
  wifi ? true,
}:
let
  # The helper commands need these. Their dependencies are added automatically.
  corePackages = [
    "alpine-baselayout-data"
    "alpine-keys"
    "apk-tools"
    "busybox"
    "bash"
    "musl"
    "kmod"
    "nano"
    "rsync"
    "cryptsetup"
    "btrfs-progs"
    "e2fsprogs"
    "e2fsprogs-extra"
    "dosfstools"
    "parted"
    "sfdisk"
    "cfdisk"
    # mkswap and swaplabel, which GParted needs. BusyBox's mkswap cannot set a UUID.
    "util-linux-misc"
    # BusyBox's blkid ignores the options GParted uses, and does not tell FAT16
    # from FAT32.
    "blkid"
    "lvm2"
    "efibootmgr"
    "dhcpcd"
    "openssh-client-default"
    "ca-certificates-bundle"
  ]
  ++ lib.optional wifi "wpa_supplicant";

  # Dependencies are added automatically.
  modules = [
    # Storage
    "ahci"
    "nvme"
    "usb-storage"
    "uas"
    "sd_mod"
    "ata_piix"
    "vmd"
    "sdhci-pci"
    "mmc_block"
    # USB controllers and input
    "xhci-pci"
    "ehci-pci"
    "uhci-hcd"
    "ohci-pci"
    "usbhid"
    "hid-generic"
    "hid-multitouch"
    "i2c-hid-acpi"
    "psmouse"
    # Provides /dev/input/mice for gpm-up.
    "mousedev"
    # Keyboards and mice in X, for gparted-up.
    "evdev"
    # Native screen resolution on Intel and NVIDIA graphics. Their firmware is
    # left out: it is for power saving and acceleration, which a text console
    # does not need. amdgpu does not even start without its firmware, so AMD
    # graphics stay on the UEFI framebuffer.
    "i915"
    "nouveau"
    # Encryption
    "dm-crypt"
    "xts"
    "aesni-intel"
    "algif_skcipher"
    # Filesystems
    "btrfs"
    "ext4"
    "vfat"
    "exfat"
    "xfs"
    "f2fs"
    "ntfs"
    "nls_cp437"
    "nls_iso8859-1"
    "nls_utf8"
    "nls_ascii"
    "efivarfs"
    "fuse"
    "loop"
    # Virtual machines, for running the checks from the chroot
    "kvm-intel"
    "kvm-amd"
    # Wired network
    "af_packet"
    "e1000"
    "e1000e"
    "igb"
    "igc"
    "r8169"
    "tg3"
    "atlantic"
    "alx"
    "atl1c"
    "sky2"
    "forcedeth"
    "r8152"
    "ax88179_178a"
    "asix"
    "cdc_ether"
    "cdc_ncm"
    # Virtual machines
    "virtio_blk"
    "virtio_scsi"
    "virtio_net"
    "virtio_pci"
  ]
  ++ lib.optionals wifi wifiModules;

  # Cards in laptops and USB adapters of the last fifteen years or so.
  wifiModules = [
    # The ciphers of WPA. mac80211 loads them when connecting.
    "ccm"
    "cmac"
    "ctr"
    "gcm"
    # Intel. iwlwifi loads one of the others, depending on the card.
    "iwlwifi"
    "iwldvm"
    "iwlmvm"
    "iwlmld"
    # Qualcomm Atheros. The newer ones talk to the card through qrtr-mhi.
    "ath9k"
    "ath9k_htc"
    "ath10k_pci"
    "ath11k_pci"
    "ath12k"
    "ath12k_wifi7"
    "qrtr-mhi"
    # Broadcom. brcmfmac loads one of the others, depending on the card.
    "brcmsmac"
    "brcmfmac"
    "brcmfmac-bca"
    "brcmfmac-cyw"
    "brcmfmac-wcc"
    # MediaTek and Ralink
    "mt7601u"
    "mt76x0u"
    "mt76x2e"
    "mt76x2u"
    "mt7915e"
    "mt7921e"
    "mt7921u"
    "mt7925e"
    "mt7925u"
    "rt2800pci"
    "rt2800usb"
    # Marvell
    "mwifiex_pcie"
    "mwifiex_usb"
    # Realtek
    "rtl8188ee"
    "rtl8192ce"
    "rtl8192cu"
    "rtl8192ee"
    "rtl8192se"
    "rtl8723ae"
    "rtl8723be"
    "rtl8821ae"
    "rtl8xxxu"
    "rtw88_8723de"
    "rtw88_8723du"
    "rtw88_8812au"
    "rtw88_8814au"
    "rtw88_8821au"
    "rtw88_8821ce"
    "rtw88_8821cu"
    "rtw88_8822be"
    "rtw88_8822bu"
    "rtw88_8822ce"
    "rtw88_8822cu"
    "rtw89_8851be"
    "rtw89_8851bu"
    "rtw89_8852ae"
    "rtw89_8852au"
    "rtw89_8852be"
    "rtw89_8852bte"
    "rtw89_8852bu"
    "rtw89_8852ce"
    "rtw89_8852cu"
    "rtw89_8922ae"
    "rtw89_8922au"
    "rtw89_8922de"
  ];
in
runCommand "alpine-recovery-rootfs-${apks.version}"
  {
    nativeBuildInputs = [
      apk-tools
      kmod
      libarchive
      zstd
    ];
  }
  ''
    mkdir keys kernel simulated $out $out/root
    repo=${apks}

    bsdtar -xf "$repo"/x86_64/alpine-keys-*.apk -C keys etc/apk/keys
    keys=$PWD/keys/etc/apk/keys
    kernelPackages=("$repo"/x86_64/linux-lts-[0-9]*.apk "$repo"/x86_64/linux-firmware-rtl_nic-*.apk)
    apk verify --keys-dir "$keys" "''${kernelPackages[@]}"

    # Install scripts need chroot. The only effects we need from them are the
    # dhcpcd user and the busybox applet links, both created below.
    install_packages() {
      apk add --usermode --no-scripts --no-network --no-cache \
        --arch x86_64 --keys-dir "$keys" --repository "$repo" "$@" \
        ${lib.escapeShellArgs (corePackages ++ extraPackages)}
    }
    # Simulating does not create the database.
    apk add --usermode --initdb --root simulated
    if ! install_packages --simulate --root "$PWD/simulated" >simulation 2>&1; then
      cat simulation >&2
      exit 1
    fi
    # The kernel's modules and firmware are selected below instead.
    if grep -q 'Installing linux-lts ' simulation; then
      echo "alpine-recovery: extraPackages must not pull in linux-lts" >&2
      exit 1
    fi
    # Its files are not in the package set.
    if grep -q 'Installing linux-firmware' simulation; then
      echo "alpine-recovery: use extraFirmware instead of linux-firmware packages" >&2
      exit 1
    fi
    install_packages --initdb --root $out/root
    chmod -R u+rwX $out/root
    # The package database stays, so that apk works in the running system.
    rm $out/root/var/log/apk.log
    for name in main community; do
      echo ${lib.escapeShellArg mirror}"/v${apks.branch}/$name"
    done > $out/root/etc/apk/repositories

    echo 'dhcpcd:x:100:101:dhcpcd:/var/lib/dhcpcd:/sbin/nologin' >> $out/root/etc/passwd
    echo 'dhcpcd:x:101:dhcpcd' >> $out/root/etc/group
    mkdir -p $out/root/var/lib/dhcpcd

    while read -r applet; do
      target=$out/root/$applet
      [ -e "$target" ] || [ -L "$target" ] && continue
      mkdir -p "$(dirname "$target")"
      ln -s /bin/busybox "$target"
    done < $out/root/etc/busybox-paths.d/busybox

    # linux-lts is unpacked by hand: installing it would pull in all firmware
    # and an initramfs generator.
    for package in "''${kernelPackages[@]}"; do
      bsdtar -xf "$package" -C kernel --exclude '.*'
    done
    chmod -R u+rwX kernel
    cp kernel/boot/vmlinuz-lts $out/vmlinuz
    mkdir -p $out/root/lib/firmware
    find kernel/lib/firmware/rtl_nic -name '*.zst' -exec zstd -q -d --rm {} +
    cp -r kernel/lib/firmware/rtl_nic $out/root/lib/firmware/

    ${lib.optionalString wifi ''
      # The channels and power allowed in each country.
      cp ${wireless-regdb}/lib/firmware/regulatory.db{,.p7s} $out/root/lib/firmware/
    ''}
    ${lib.optionalString (extraFirmware != [ ]) ''
      (
        cd ${linux-firmware}/lib/firmware
        # Patterns may match several files, but are not split at spaces.
        shopt -s nullglob
        IFS=
        for pattern in ${lib.escapeShellArgs extraFirmware}; do
          case $pattern in
            /* | *..*)
              echo "alpine-recovery: invalid firmware pattern: $pattern" >&2
              exit 1
              ;;
          esac
          files=($pattern)
          if [ ''${#files[@]} -eq 0 ] || [ ! -e "''${files[0]}" ]; then
            echo "alpine-recovery: no firmware matches: $pattern" >&2
            exit 1
          fi
          # Links often point to files outside the pattern.
          cp -rL --no-preserve=mode --parents -- "''${files[@]}" $out/root/lib/firmware/
        done
      )
    ''}
    version=$(basename kernel/lib/modules/*)
    rm -f "kernel/lib/modules/$version/vmlinuz"
    # nixpkgs' kmod has no zlib support and silently skips .ko.gz files.
    find kernel -name '*.ko.gz' -exec gunzip {} +
    depmod -b kernel "$version"

    for module in ${lib.escapeShellArgs (modules ++ extraKernelModules)}; do
      if ! modprobe -d kernel -S "$version" --show-depends "$module" >> depends; then
        echo "alpine-recovery: unknown kernel module: $module" >&2
        exit 1
      fi
    done
    mkdir -p "$out/root/lib/modules/$version"
    cp kernel/lib/modules/$version/modules.{builtin,builtin.modinfo,order} \
      "$out/root/lib/modules/$version/"
    sed -n 's|^insmod .*\(lib/modules/[^ ]*\).*|\1|p' depends | sort -u |
      (cd kernel && xargs cp --parents -t $out/root)
    depmod -b $out/root "$version"
  ''
