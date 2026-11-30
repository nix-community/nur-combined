{
  lib,
  linuxPackages,
  kernel ? linuxPackages.kernel,
  rustPlatform,
  python3,
  kmod,
  binutils,
  writeShellScript,
  sources,
  source ? sources.nvdriver,
}:

let
  inherit (kernel) stdenv;
  inherit (stdenv.hostPlatform) isAarch64;
  rustTarget = "${stdenv.hostPlatform.rust.platform.arch}-unknown-none";
  rustcWrapper = writeShellScript "nvdriver-rustc" ''
    exec rustc --sysroot="$NV_RUST_SYSROOT" "$@"
  '';
  rustArchFlags =
    if isAarch64 then
      [
        "-C"
        "code-model=small"
        "-C"
        "target-feature=-neon,-fp-armv8"
      ]
    else
      [
        "-C"
        "code-model=kernel"
        "-C"
        "no-redzone=yes"
      ];
  kernelBuildDir = "${kernel.dev}/lib/modules/${kernel.modDirVersion}/build";
in
stdenv.mkDerivation (finalAttrs: {
  pname = "${source.pname}-${kernel.version}";
  inherit (source) version src;

  __structuredAttrs = true;
  strictDeps = true;

  nativeBuildInputs = kernel.moduleBuildDependencies ++ [
    python3
    kmod
    binutils
  ];

  hardeningDisable = [
    "pic"
    "format"
  ];

  enableParallelBuilding = true;

  patches = [ ./0001-fix-kernel-compat.patch ];

  makeFlags = kernel.commonMakeFlags ++ [
    # utils.mk reads KERNEL_SOURCES/KERNEL_OUTPUT (falling back to SYSSRC/SYSOUT);
    # DEPMOD=true skips host depmod during sandboxed install.
    "KERNEL_UNAME=${kernel.modDirVersion}"
    "KERNEL_SOURCES=${kernelBuildDir}"
    "KERNEL_OUTPUT=${kernelBuildDir}"
    "SYSSRC=${kernelBuildDir}"
    "SYSOUT=${kernelBuildDir}"
    "RUSTC=${rustcWrapper}"
    "DEPMOD=true"
  ];

  buildFlags = [ "modules" ];

  preBuild = ''
    export NV_RUST_SYSROOT="$PWD/.rust-sysroot"
    local sysrootLib="$NV_RUST_SYSROOT/lib/rustlib/${rustTarget}/lib"
    mkdir -p "$sysrootLib"

    local -a rustCoreFlags=(
      --edition=2024
      --crate-type=rlib
      --target=${rustTarget}
      -C opt-level=2
      -C panic=abort
      -C relocation-model=static
      ${lib.escapeShellArgs rustArchFlags}
      -C force-frame-pointers=yes
      -C overflow-checks=yes
      -C debuginfo=1
      -C embed-bitcode=yes
      --cap-lints=allow
    )

    RUSTC_BOOTSTRAP=1 rustc "''${rustCoreFlags[@]}" \
      --crate-name core \
      "${rustPlatform.rustLibSrc}/core/src/lib.rs" \
      -o "$sysrootLib/libcore.rlib"

    RUSTC_BOOTSTRAP=1 rustc "''${rustCoreFlags[@]}" \
      --crate-name compiler_builtins \
      --cfg 'feature="compiler-builtins"' \
      --cfg 'feature="arch"' \
      --cfg 'feature="unmangled-names"' \
      --extern "core=$sysrootLib/libcore.rlib" \
      "${rustPlatform.rustLibSrc}/compiler-builtins/compiler-builtins/src/lib.rs" \
      -o "$sysrootLib/libcompiler_builtins.rlib"

  '';

  postBuild = ''
    for bridge in uvm_bridge modeset_bridge; do
      make "''${makeFlags[@]}" \
        -C ${kernelBuildDir} \
        M="$PWD/kernel-open/$bridge" \
        KBUILD_EXTRA_SYMBOLS="$PWD/kernel-open/Module.symvers" \
        modules
    done
  '';

  installPhase = ''
    runHook preInstall

    for subdir in kernel-open kernel-open/uvm_bridge kernel-open/modeset_bridge; do
      make "''${makeFlags[@]}" \
        -C ${kernelBuildDir} \
        M="$PWD/$subdir" \
        INSTALL_MOD_PATH="$out" \
        INSTALL_MOD_DIR="updates/nvdriver" \
        DEPMOD=true \
        modules_install
    done

    install -Dm644 NOTICE.txt "$out/share/licenses/nvdriver/NOTICE.txt"
    install -Dm644 licenses/supported-gpus.txt "$out/share/licenses/nvdriver/supported-gpus.txt"

    runHook postInstall
  '';

  meta = {
    description = "Clean-room open-source #![no_std] Rust Linux kernel driver for NVIDIA GPUs";
    homepage = "https://github.com/QuixiAI/nvdriver";
    license = with lib.licenses; [
      gpl2Only
      mit
      zlib
    ];
    maintainers = with lib.maintainers; [ moraxyc ];
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
  };
})
