{
  lib,
  runCommand,
  qemu,
  OVMF,
  python3,
  mtools,
  dosfstools,
  gptfdisk,
  quibble,
  zfs-uefi,
  fetchurl,
}:

# Boots a real Windows 11 installation whose \Windows lives on an *encrypted*
# ZFS dataset, from scratch, with no hand-prepared images.
#
# The test is three QEMU runs of one disk set:
#
#   install    Windows Setup installs unattended from the pinned ISO (the
#              answer file comes on a floppy), first logon copies the tools off
#              the removable disk and shuts down;
#   provision  the guest boots with the pool disk attached, installs OpenZFS,
#              creates `tank/win` with `encryption=on`, copies the Windows tree
#              onto it, replaces the SYSTEM hive with a consistent `reg save`
#              copy that has OpenZFS as a boot-start driver, sets bootfs and
#              exports the pool;
#   boot       the pool disk alone is booted through quibble + zfs.efi, the
#              driver's passphrase prompt is answered over QMP, and the loader
#              must read ntoskrnl.exe from the unlocked dataset.
#
# The last step is where the check stops: it proves the loader can unlock the
# dataset and start the kernel from it.  Windows reaching its desktop from that
# dataset is still the open experiment; see ../../zf/zfs-uefi/TODO.md.
#
# Everything runs under KVM (the test declares the kvm system feature): a
# Windows install plus a full tree copy under TCG would take many hours.
let
  # Same image as quibble's windows-iso-vm-boot check, so the real-Windows
  # fixture stays one pinned artifact.
  windowsIso = fetchurl {
    url = "https://software-static.download.prss.microsoft.com/dbazure/888969d5-f34g-4e03-ac9d-1f9786c66749/26200.6584.250915-1905.25h2_ge_release_svc_refresh_CLIENTENTERPRISEEVAL_OEMRET_x64FRE_zh-cn.iso";
    hash = "sha256-e0rIc5G2WfdyQiloK2QiViiaHABQQFYknw8SApFX09I=";
  };

  # OpenZFS on Windows: the guest installs this, then creates the pool with it.
  # 2.4.4 is the release the earlier experiments were done with.
  openzfs = fetchurl {
    name = "OpenZFSOnWindows-2.4.4.exe";
    url = "https://github.com/openzfsonwindows/openzfs/releases/download/zfswin-2.4.4/OpenZFSOnWindows-2.4.4.exe";
    hash = "sha256-sl7jWEtGjyyfgc7zoT5B5IFzYb+cPrv2CGSFY/a9cZs=";
  };

  # The OpenZFS installer needs the VC++ runtime and fails without it.
  vcRedist = fetchurl {
    name = "vc_redist.x64.exe";
    url = "https://aka.ms/vs/17/release/vc_redist.x64.exe";
    hash = "sha256-zA/w6x3D9RiK5jAPrvMr9b7rpL3W6ORFqRhAcglrcTs=";
  };

  # zfs.efi with the test-only serial patch, so the driver's prompt, key load
  # and file reads can be checked from the serial log instead of a screenshot.
  zfsSerial = zfs-uefi.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ ./serial-test.patch ];
  });
in
runCommand "windows-zfs-boot"
  {
    nativeBuildInputs = [
      qemu
      python3
      mtools
      dosfstools
      gptfdisk
    ];
    requiredSystemFeatures = [ "kvm" ];

    # The unattended install and the tree copy dominate; KVM makes the whole
    # run take about an hour, so leave generous headroom.
    meta = {
      description = "Install Windows 11 unattended, provision an encrypted ZFS dataset with its tree, and boot the pool through quibble + zfs.efi";
      timeout = 18000;
    };

    OVMF = "${OVMF.fd}";
    WINDOWS_ISO = "${windowsIso}";
    ZFS_EFI = "${zfsSerial}/share/zfs-uefi/zfs.efi";
    QUIBBLE = "${quibble}";
    QUIBBLE_FONT = "${quibble}/share/quibble/font.ttf";
    VC_REDIST = "${vcRedist}";
    OPENZFS_EXE = "${openzfs}";
  }
  ''
    export HOME=$TMPDIR
    export WORK=$TMPDIR/work
    mkdir -p "$WORK" "$out"

    python3 ${./windows}/run.py all

    cp "$WORK"/serial-install.log "$WORK"/serial-provision.log \
      "$WORK"/serial-boot.log "$out"/ 2>/dev/null || true
    cp "$WORK"/*.ppm "$out"/ 2>/dev/null || true
    echo "encrypted dataset booted through quibble + zfs.efi" > "$out/result.txt"
  ''
