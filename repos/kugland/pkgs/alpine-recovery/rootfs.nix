# Alpine's own tree in root/, with the kernel's modules and firmware, and the
# kernel in vmlinuz.
{
  lib,
  runCommand,
  apk-tools,
  kmod,
  zstd,
  linux-firmware,
  wireless-regdb,
  apks,
  extraPackages,
  extraKernelModules,
  extraFirmware,
}:
let
  contents = import ./contents.nix;
in
runCommand "alpine-recovery-rootfs-${apks.version}" {
  __structuredAttrs = true;
  nativeBuildInputs = [
    apk-tools
    kmod
    zstd
  ];
  repository = "${apks}";
  linuxFirmware = "${linux-firmware}/lib/firmware";
  regulatoryDb = "${wireless-regdb}/lib/firmware/regulatory.db";
  alpinePackages = contents.packages ++ extraPackages;
  kernelModules = lib.concatLists (lib.attrValues contents.kernelModules) ++ extraKernelModules;
  firmwarePatterns = extraFirmware;
} "source ${./build-rootfs.sh}"
