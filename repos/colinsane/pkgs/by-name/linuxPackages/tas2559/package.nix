# driver for the tas2556 audio amp (used by Xiaomi Pocophone)
# see: <repo:sdm845-mainline/linux:sound/soc/codecs/tas2559.c>
{
  buildPackages,
  kernel,
  kmodigest,
  lib,
  stdenv,
}:

stdenv.mkDerivation {
  pname = "tas2559";
  version = "0-unstable-2026-12-06";

  src = ./.;

  hardeningDisable = [ "pic" ];
  nativeBuildInputs = kernel.moduleBuildDependencies ++ [
    kmodigest
  ];

  makeFlags = [
    "KERNEL_DIR=$(buildRoot)"
    "INSTALL_MOD_PATH=$(out)/lib/modules/${kernel.modDirVersion}/kernel"
    "O=$(buildRoot)"
    "CC=${stdenv.cc}/bin/${stdenv.cc.targetPrefix}cc"
    "HOSTCC=${buildPackages.stdenv.cc}/bin/${buildPackages.stdenv.cc.targetPrefix}cc"
    "HOSTLD=${buildPackages.stdenv.cc.bintools}/bin/${buildPackages.stdenv.cc.targetPrefix}ld"
    "ARCH=${stdenv.hostPlatform.linuxArch}"
  ]
  ++ lib.optionals (stdenv.hostPlatform != stdenv.buildPlatform) [
    "CROSS_COMPILE=${stdenv.cc.targetPrefix}"
  ];

  preConfigure = ''
    # starting with linux 6.13.0 it wants to write to `KERNEL_DIR`, so we copy that here to make it writable
    cp -R ${kernel.dev}/lib/modules/${kernel.modDirVersion}/build .
    export buildRoot=$(pwd)/build

    chmod u+w -R build
  '';

  postInstall = ''
    # sign the module the same way the in-tree ones are signed, so that `aggregateModules`
    # can merge its `.ko.cer` into `modules.cer` (see nixpkgs `kernel/build.nix`):
    find $out -name '*.ko' -exec kmodigest {} \;

    # the modules shipped in-tree are .xz, so if i want to replace those i need to also xz this module:
    find $out -name '*.ko' -exec xz {} \;
  '';

  passthru.moduleNames = [
    "snd-soc-tas2559"
  ];

  meta = {
    description = "ALSA SoC driver for Texas Instruments TAS2559 High Performance 4W Smart Amplifier; used by Xiaomi Pocophone";
  };
}
