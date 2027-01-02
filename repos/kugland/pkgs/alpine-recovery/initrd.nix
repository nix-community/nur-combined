# The initramfs, which is the whole system: Alpine's own tree, then root/, then
# the files of etc.nix.
{
  runCommand,
  cpio,
  zstd,
  apks,
  rootfs,
  etc,
  compressionLevel,
}:
runCommand "alpine-recovery-initrd-${apks.version}" {
  nativeBuildInputs = [
    cpio
    zstd
  ];
  alpineRoot = "${rootfs}/root";
  ownRoot = ./root;
  inherit etc compressionLevel;
} "source ${./build-initrd.sh}"
