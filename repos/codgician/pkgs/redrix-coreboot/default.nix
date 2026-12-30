{
  lib,
  gcc14Stdenv,
  fetchFromGitHub,
  coreboot-toolchain,
  pkgsCross,
  redrix-ec,
  python3,
  bison,
  flex,
  pkg-config,
  ncurses,
  openssl,
  zlib,
  libuuid,
  nasm,
  imagemagick,
  which,
  perl,
}:

let
  toolchain = coreboot-toolchain.i386;
  # EDK2's LVGL renderer needs the hosted compiler's standard C headers.
  payloadCC = pkgsCross.gnu64.gcc14Stdenv.cc;
  # The commit coreboot 2612.0 selects plus its next one, without which Linux's
  # TPM commands time out ("Release locality after Tcg2 measurements"). The one
  # after that lets setup and the OS turn measured boot off.
  edk2 = fetchFromGitHub {
    owner = "MrChromebox";
    repo = "edk2";
    rev = "d9815c51830e362a7c0003bc11454db908d8906f";
    fetchSubmodules = true;
    hash = "sha256-smuF0+VjMsFT/e1Gw/HDRFtbwdqknkbfe4MzD9bTU2k=";
  };
in
gcc14Stdenv.mkDerivation (finalAttrs: {
  pname = "redrix-coreboot";
  version = "26.12-unstable.88-g3275f8957f3f";

  src = fetchFromGitHub {
    owner = "MrChromebox";
    repo = "coreboot";
    rev = "3275f8957f3f0fd27b1109e81ce5b0eba7071081";
    fetchSubmodules = true;
    hash = "sha256-7PqFinH0JUKX6zgnBQMCKUfzDz6JW/G0OTUgYVG77oM=";
  };

  nativeBuildInputs = [
    toolchain
    payloadCC
    payloadCC.cc
    python3
    bison
    flex
    pkg-config
    nasm
    imagemagick
    which
    perl
  ];
  buildInputs = [
    ncurses
    openssl
    zlib
    libuuid
  ];
  strictDeps = true;
  hardeningDisable = [ "all" ];
  dontStrip = true;
  enableParallelBuilding = true;
  firmwareIdentity = finalAttrs.version;

  # Resolve through PATH: Nix puts gcc and its gcc-ar helper in separate outputs.
  GCC_BIN = payloadCC.targetPrefix;

  postUnpack = ''
    mkdir -p "$sourceRoot/payloads/external/edk2/workspace/mrchromebox"
    cp -r ${edk2}/. "$sourceRoot/payloads/external/edk2/workspace/mrchromebox/"
    chmod -R u+w "$sourceRoot"
  '';

  patches = [
    # Upstream unconditionally fetches/checks out EDK2 even when it is already
    # present. Nix supplies the complete pinned source before the build instead.
    ./edk2-offline.patch
    # If these two pads are locked, a reboot leaves them in GPIO mode and the
    # right USB-C port gets no USB4 link.
    ./usb4-sideband-pads.patch
  ];

  postPatch = ''
    patchShebangs util 3rdparty/vboot payloads/external/edk2
  '';

  makeFlags = [
    "V=1"
    "XGCCPATH=${toolchain}/bin/"
    "UPDATED_SUBMODULES=1"
    "CPUS=$(NIX_BUILD_CORES)"
    "BUILD_TIMELESS=1"
    "KERNELVERSION=${finalAttrs.firmwareIdentity}"
  ];

  configurePhase = ''
    runHook preConfigure
    cp configs/adl/config.redrix.uefi .config
    cp ${redrix-ec}/share/firmware/redrix-ec/ec.RW.flat redrix-ec.RW.flat
    # Keep the ACPI reclaim and NVS bins large enough for stable hibernation
    # memory maps with EDK2's TCG2 event log.
    util/scripts/config \
      --set-str EC_GOOGLE_CHROMEEC_FIRMWARE_FILE redrix-ec.RW.flat \
      --set-str EDK2_TAG_OR_REV '${edk2.rev}' \
      --set-str EDK2_CUSTOM_BUILD_PARAMS \
        "--pcd gUefiPayloadPkgTokenSpaceGuid.PcdMemoryTypeEfiACPIReclaimMemory=0x40 --pcd gUefiPayloadPkgTokenSpaceGuid.PcdMemoryTypeEfiACPIMemoryNVS=0x20"
    make "''${makeFlagsArray[@]}" olddefconfig
    grep -qx 'CONFIG_EDK2_TAG_OR_REV="${edk2.rev}"' .config
    # Sealing policies depend on these PCRs, bank and event log format.
    grep -qx 'CONFIG_EDK2_CUSTOM_BUILD_PARAMS=".*PcdMemoryTypeEfiACPIReclaimMemory=0x40.*"' .config
    grep -qx 'CONFIG_EDK2_CUSTOM_BUILD_PARAMS=".*PcdMemoryTypeEfiACPIMemoryNVS=0x20.*"' .config
    if grep -qx 'CONFIG_EDK2_DISABLE_TPM=y' .config; then exit 1; fi
    for option in TPM_MEASURED_BOOT=y TPM_LOG_TPM2=y TPM_HASH_SHA256=y PCR_SRTM=2 EDK2_GSC_TPM=y; do
      grep -qx "CONFIG_$option" .config
    done
    runHook postConfigure
  '';

  doCheck = true;
  checkPhase = ''
    runHook preCheck
    test "$(stat -c %s build/coreboot.rom)" = 33554432
    grep -qx CONFIG_BOARD_GOOGLE_REDRIX=y .config
    grep -qx CONFIG_PAYLOAD_EDK2=y .config
    grep -Fx '#define COREBOOT_VERSION "${finalAttrs.firmwareIdentity}"' build/build.h
    build/cbfstool build/coreboot.rom print > cbfs.txt
    build/cbfstool build/coreboot.rom extract -n ecrw -f ecrw.extracted
    cmp redrix-ec.RW.flat ecrw.extracted
    build/cbfstool build/coreboot.rom extract -n ecrw.hash -f ecrw.hash.extracted
    openssl dgst -sha256 -binary redrix-ec.RW.flat > ecrw.hash.expected
    cmp ecrw.hash.expected ecrw.hash.extracted
    grep -q 'fallback/payload' cbfs.txt
    runHook postCheck
  '';

  installPhase = ''
    runHook preInstall
    firmwareDir="$out/share/firmware/redrix-coreboot"
    mkdir -p "$firmwareDir"
    cp build/coreboot.rom build/UEFIPAYLOAD.fd "$firmwareDir/"
    cp .config "$firmwareDir/coreboot.config"
    cp cbfs.txt "$firmwareDir/"
    printf '%s\n' '${finalAttrs.src.rev}' > "$firmwareDir/source-revision"
    printf '%s\n' "$version" > "$firmwareDir/package-version"
    printf '%s\n' "$firmwareIdentity" > "$firmwareDir/firmware-version"
    printf '%s\n' '${edk2.rev}' > "$firmwareDir/edk2-source-revision"
    cp ${redrix-ec}/share/firmware/redrix-ec/source-revision "$firmwareDir/ec-source-revision"
    cp ${redrix-ec}/share/firmware/redrix-ec/firmware-version "$firmwareDir/ec-firmware-version"
    (cd "$firmwareDir"; sha256sum coreboot.rom UEFIPAYLOAD.fd > SHA256SUMS)
    runHook postInstall
  '';

  passthru = {
    inherit redrix-ec edk2;
    updateScript = ./update.sh;
  };

  meta = {
    description = "Redrix coreboot UEFI firmware with codgician's EC firmware";
    homepage = "https://github.com/MrChromebox/coreboot";
    license = with lib.licenses; [
      gpl2Only
      bsd2Patent
      unfreeRedistributableFirmware
    ];
    sourceProvenance = with lib.sourceTypes; [
      fromSource
      binaryFirmware
    ];
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    maintainers = [ lib.maintainers.codgician ];
  };
})
