# Out-of-tree build of the in-tree novatek-nt36672a display driver, to allow easier patching.
{
  buildPackages,
  kernel,
  kmodigest,
  lib,
  stdenv,
}:

stdenv.mkDerivation {
  pname = "pocophone-nt36672a";
  version = "${kernel.version}";

  inherit (kernel) src;

  patches = [
    ./0165-drm-panel-nt36672a-move-dsi-commands-from-prepare-un.patch
  ];

  postPatch = ''
    cd drivers/gpu/drm/panel/
    cp ${./Makefile} ./Makefile
  '';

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
    cp -R ${kernel.dev}/lib/modules/${kernel.modDirVersion}/build .
    export buildRoot=$(pwd)/build
  '';

  postInstall = ''
    # sign the module the same way the in-tree ones are signed, so that `aggregateModules`
    # can merge its `.ko.cer` into `modules.cer` (see nixpkgs `kernel/build.nix`):
    find $out -name '*.ko' -exec kmodigest {} \;

    # the modules shipped in-tree are .xz, so if i want to replace those i need to also xz this module:
    find $out -name '*.ko' -exec xz {} \;
  '';

  passthru.moduleNames = [
    "panel_novatek_nt36672a"
  ];

  meta = {
    description = "Novatek nt36672a display driver used by Xiaomi Pocophone, with non-upstream bugfixes";
  };
}
