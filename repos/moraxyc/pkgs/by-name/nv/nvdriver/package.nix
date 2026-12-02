{
  lib,
  linuxPackages,
  kernel ? linuxPackages.kernel,
  callPackage,
  fetchurl,
  rustPlatform,
  python3,
  kmod,
  writeShellScript,
  sources,
  source ? sources.nvdriver,
}:

let
  inherit (kernel) stdenv;
  rustcWrapper = writeShellScript "nvdriver-rustc" ''
    exec rustc --sysroot="$NV_RUST_SYSROOT" "$@"
  '';
  kernelBuildDir = "${kernel.dev}/lib/modules/${kernel.modDirVersion}/build";

  # The NVIDIA release whose userspace nvidia_rs talks to (its driver_version default).
  referenceVersion = "580.178.04";
  referenceSha256X86 = "sha256-WXWobuRb/8tib1GuM9EWmxCBhqLqR61lHnLxP6S21vk=";
in
stdenv.mkDerivation (finalAttrs: {
  pname = "${source.pname}-${kernel.version}";
  inherit (source) version src;

  __structuredAttrs = true;
  strictDeps = true;

  nativeBuildInputs = kernel.moduleBuildDependencies ++ [
    python3
    kmod
  ];

  enableParallelBuilding = true;

  makeFlags = kernel.commonMakeFlags ++ [
    # tools/check_kernel_module.py reads KERNEL_OUTPUT from the environment to
    # pick the IBT/retpoline/rethunk/SLS checks it enforces.
    "KERNEL_OUTPUT=${kernelBuildDir}"
    "RUSTC=${rustcWrapper}"
    "DEPMOD=true"
  ];

  buildFlags = [ "modules" ];

  # rustc ships no core for the *-unknown-none targets. Build it with the flags
  # utils.mk derives from the kernel .config so the fat-LTO module stays uniform.
  preBuild = ''
    local rustFlagsLine
    rustFlagsLine=$(make -s --no-print-directory -C src/nvidia "''${makeFlags[@]}" \
      --eval='nvPrintRustFlags: ; @echo $(RUST_KERNEL_TARGET) $(RUST_COMMON)' nvPrintRustFlags)
    local -a rustFlags
    read -ra rustFlags <<<"$rustFlagsLine"
    local target=''${rustFlags[0]}
    rustFlags=("''${rustFlags[@]:1}" --crate-type=rlib --cap-lints=allow)

    export NV_RUST_SYSROOT="$PWD/.rust-sysroot"
    local sysrootLib="$NV_RUST_SYSROOT/lib/rustlib/$target/lib"
    mkdir -p "$sysrootLib"

    RUSTC_BOOTSTRAP=1 rustc "''${rustFlags[@]}" \
      --crate-name core \
      "${rustPlatform.rustLibSrc}/core/src/lib.rs" \
      -o "$sysrootLib/libcore.rlib"

    RUSTC_BOOTSTRAP=1 rustc "''${rustFlags[@]}" \
      --crate-name compiler_builtins \
      --cfg 'feature="compiler-builtins"' \
      --cfg 'feature="arch"' \
      --cfg 'feature="unmangled-names"' \
      --extern "core=$sysrootLib/libcore.rlib" \
      "${rustPlatform.rustLibSrc}/compiler-builtins/compiler-builtins/src/lib.rs" \
      -o "$sysrootLib/libcompiler_builtins.rlib"
  '';

  # Upstream's uvm-bridge/modeset-bridge targets also check symbols against the
  # stock modules via `modinfo nvidia-uvm`, which the sandbox lacks.
  postBuild = ''
    for bridge in uvm_bridge modeset_bridge; do
      make "''${makeFlags[@]}" \
        -C ${kernelBuildDir} \
        M="$PWD/kernel-open/$bridge" \
        KBUILD_EXTRA_SYMBOLS="$PWD/kernel-open/Module.symvers" \
        modules
    done
  '';

  installFlags = [ "INSTALL_MOD_PATH=${placeholder "out"}" ];
  installTargets = [ "modules_install" ];

  # Upstream modules_install stages only kernel-open/, not the bridges.
  postInstall = ''
    for bridge in uvm_bridge modeset_bridge; do
      make "''${makeFlags[@]}" "''${installFlags[@]}" \
        -C ${kernelBuildDir} \
        M="$PWD/kernel-open/$bridge" \
        modules_install
    done

    install -Dm644 -t "$out/share/licenses/nvdriver" NOTICE.txt licenses/supported-gpus.txt
  '';

  allowedReferences = [ ];

  passthru = {
    # Kernel modules come from this package; only the userspace and the GSP
    # firmware of this build are used. With no openSha256, mkDriver requires
    # nixpkgs.config.nvidia.acceptLicense and skips the firmware output by default.
    driver =
      (linuxPackages.nvidiaPackages.mkDriver {
        version = referenceVersion;
        sha256_64bit = referenceSha256X86;
        sha256_aarch64 = "sha256-71nsXSSFDhLW91UOwffPhNtTqEzpxj6zulXvXtDE8Ek=";
        useSettings = false;
        usePersistenced = false;
      }).override
        { firmware = true; };

    firmware = callPackage ./firmware.nix {
      inherit (finalAttrs) src version;
      inherit referenceVersion;
      # The pre-GSP packs are cut from the x86_64 RM object on every host.
      referenceInstaller = fetchurl {
        url = "https://download.nvidia.com/XFree86/Linux-x86_64/${referenceVersion}/NVIDIA-Linux-x86_64-${referenceVersion}.run";
        hash = referenceSha256X86;
      };
    };
  };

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
