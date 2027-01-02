# What every image has. Dependencies are added automatically.
rec {
  packages = [
    "alpine-baselayout-data"
    "alpine-keys"
    "apk-tools"
    "bash"
    # BusyBox's blkid ignores the options that GParted uses.
    "blkid"
    "btrfs-progs"
    "busybox"
    "ca-certificates-bundle"
    "cfdisk"
    "cryptsetup"
    "dhcpcd"
    "dosfstools"
    "e2fsprogs"
    "e2fsprogs-extra"
    "efibootmgr"
    "kmod"
    "lvm2"
    "musl"
    "nano"
    "openssh-client-default"
    "parted"
    "rsync"
    "sfdisk"
    # For GParted: BusyBox's mkswap cannot set a UUID.
    "util-linux-misc"
    "wpa_supplicant"
  ];

  kernelModules = {
    storage = [
      "ahci"
      "ata_piix"
      "mmc_block"
      "nvme"
      "sd_mod"
      "sdhci-pci"
      "uas"
      "usb-storage"
      "vmd"
    ];

    usb = [
      "ehci-pci"
      "ohci-pci"
      "uhci-hcd"
      "xhci-pci"
    ];

    input = [
      "hid-generic"
      "hid-multitouch"
      "i2c-hid-acpi"
      "psmouse"
      "usbhid"
      # For X, in gparted-up.
      "evdev"
      # For gpm-up.
      "mousedev"
    ];

    # These two work without their firmware. amdgpu does not.
    graphics = [
      "i915"
      "nouveau"
    ];

    encryption = [
      "aesni-intel"
      "algif_skcipher"
      "dm-crypt"
      "xts"
    ];

    # Only types that a disk can have.
    filesystems = [
      "btrfs"
      "exfat"
      "ext4"
      "f2fs"
      "ntfs"
      "vfat"
      "xfs"
    ];

    filesystemSupport = [
      "efivarfs"
      "fuse"
      "loop"
      "nls_ascii"
      "nls_cp437"
      "nls_iso8859-1"
      "nls_utf8"
    ];

    # For running this repository's checks from the chroot.
    virtualMachineHost = [
      "kvm-amd"
      "kvm-intel"
    ];

    virtualMachineGuest = [
      "virtio_blk"
      "virtio_net"
      "virtio_pci"
      "virtio_scsi"
    ];

    wired = [
      "af_packet"
      "alx"
      "asix"
      "atl1c"
      "atlantic"
      "ax88179_178a"
      "cdc_ether"
      "cdc_ncm"
      "e1000"
      "e1000e"
      "forcedeth"
      "igb"
      "igc"
      "r8152"
      "r8169"
      "sky2"
      "tg3"
    ];

    # mac80211 loads these when it connects.
    wifiCiphers = [
      "ccm"
      "cmac"
      "ctr"
      "gcm"
    ];

    # Some drivers, such as iwlwifi and brcmfmac, load another one for the card.
    wifi = [
      # Intel
      "iwldvm"
      "iwlmld"
      "iwlmvm"
      "iwlwifi"
      # Qualcomm Atheros
      "ath10k_pci"
      "ath11k_pci"
      "ath12k"
      "ath12k_wifi7"
      "ath9k"
      "ath9k_htc"
      "qrtr-mhi"
      # Broadcom
      "brcmfmac"
      "brcmfmac-bca"
      "brcmfmac-cyw"
      "brcmfmac-wcc"
      "brcmsmac"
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
  };

  # The filesystem types that these modules can mount.
  fsTypes = kernelModules.filesystems ++ [
    "auto"
    "ext2"
    "ext3"
  ];
}
