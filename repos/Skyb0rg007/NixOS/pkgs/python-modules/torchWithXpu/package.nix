# PyTorch with the Intel GPU (XPU) backend, built with the open-source DPC++
# compiler (intel-llvm) and ahead-of-time compiled SYCL kernels.
#
# oneMKL's SYCL interfaces, oneCCL and PTI are not packaged, so USE_ONEMKL_XPU,
# USE_XCCL and XPU_ENABLE_KINETO are off.
{
  lib,
  callPackage,
  fetchFromGitHub,
  runCommand,
  writeShellScript,
  gitMinimal,
  torch,
  intel-llvm,
  intel-compute-runtime,
  level-zero,
  ocl-icd,
  opencl-headers,

  # Devices to compile kernels for, e.g. [ "arl-h" ]. There is no JIT fallback, so
  # other devices won't work. Empty means all of upstream's defaults.
  gpuTargets ? [ ],
}:
let
  # USM pools can't be created without this fix.
  intel-llvm' = callPackage ./intel-llvm.nix { inherit intel-llvm; };

  torch' = torch.override {
    cudaSupport = false;
    rocmSupport = false;
  };
  inherit (torch') stdenv;

  setBool = v: if v then "1" else "0";

  # https://github.com/intel/torch-xpu-ops/blob/main/cmake/BuildFlags.cmake (AOT_TARGETS)
  defaultXpuTargets = [
    "pvc"
    "bmg"
    "dg2"
    "arl-h"
    "mtl-h"
    "lnl-m"
    "ptl-h"
    "ptl-u"
  ];
  xpuTargets = if gpuTargets != [ ] then gpuTargets else defaultXpuTargets;

  # SYCL-TLA (flash attention) kernels are only built for, and only run on, these targets
  syclTlaSupport = lib.any (
    t:
    lib.elem t [
      "pvc"
      "bmg"
      "cri"
    ]
  ) xpuTargets;

  # ATen XPU kernels, normally `git clone`d during the build.
  # Must match the commit in third_party/xpu.txt (checked in postPatch).
  torch-xpu-ops-src = fetchFromGitHub {
    owner = "intel";
    repo = "torch-xpu-ops";
    rev = "1dda266ddce157e43453a12432f3a35619981456";
    hash = "sha256-z/4gAt/DJu8xAzWhRQ8t/1a9+N6oSVoe5L/idmk6aQc=";
  };

  # oneDNN built with the SYCL GPU runtime, normally `git clone`d during the build.
  # See GIT_TAG under USE_XPU in cmake/Modules/FindMKLDNN.cmake.
  onednn-xpu-src = fetchFromGitHub {
    owner = "uxlfoundation";
    repo = "oneDNN";
    tag = "v3.13.3";
    hash = "sha256-DD2PnDWDF5WMjBe1UK6X6saOmP6cWytqvRshKchZRGg=";
  };

  # See GIT_TAG in cmake/SYCLTLA.cmake of torch-xpu-ops.
  sycl-tla-src = fetchFromGitHub {
    owner = "intel";
    repo = "sycl-tla";
    tag = "v0.9";
    hash = "sha256-1SoigLIqRCdaVmuY7bHtd6hT8dBtH+brd6Vw1zssEuM=";
  };

  # Host compiler for oneDNN's SYCL sources (-fsycl-host-compiler). When the cc-wrapped
  # clang calls the cc-wrapped g++, both wrappers share a suffixSalt, so g++ would inherit
  # clang's already-expanded flags (--gcc-toolchain, -nostdlibinc, -cxx-isystem, ...).
  # Reset that state so the g++ wrapper recomputes its flags from NIX_CFLAGS_COMPILE.
  sycl-host-cxx = writeShellScript "sycl-host-c++" ''
    for var in NIX_CC_WRAPPER_FLAGS_SET NIX_CFLAGS_COMPILE NIX_CFLAGS_COMPILE_BEFORE NIX_CFLAGS_LINK NIX_CXXSTDLIB_COMPILE NIX_CXXSTDLIB_LINK; do
      unset "''${var}_${stdenv.cc.suffixSalt}"
    done
    exec ${stdenv.cc}/bin/${stdenv.cc.targetPrefix}c++ "$@"
  '';

  # PyTorch's open-source SYCL toolchain support looks for `dpclang`/`dpclang++`.
  # intel-llvm ships those names, but only as unwrapped binaries; point them at the
  # cc-wrapped clang so that libc/libstdc++ headers and the SYCL headers are found.
  # Fortify hardening is disabled for SYCL sources: _FORTIFY_SOURCE turns small
  # memcpys in device code (e.g. c10::Half bit casts) into __memcpy_chk calls, which
  # can't be resolved on the GPU and make IGC take hours and tens of GB per kernel.
  # The cc-wrapper re-adds -D_FORTIFY_SOURCE after user flags, so -U doesn't work.
  # Filter both variables: the wrapper appends NIX_HARDENING_ENABLE to the salted one.
  # The host pass of torch-xpu-ops kernels also runs through dpclang, and oneDNN's
  # (sycl-host-cxx) inherits this, so both are built without fortify too.
  mkDpclang =
    name:
    writeShellScript "dp${name}" ''
      for var in NIX_HARDENING_ENABLE NIX_HARDENING_ENABLE_${stdenv.cc.suffixSalt}; do
        [[ -v $var ]] || continue
        hardening=()
        for flag in ''${!var}; do
          [[ $flag == fortify || $flag == fortify3 ]] || hardening+=("$flag")
        done
        export "$var=''${hardening[*]}"
      done
      exec ${intel-llvm'}/bin/${name} "$@"
    '';
  dpclang-wrapped = runCommand "dpclang-wrapped" { } ''
    mkdir -p $out/bin
    ln -s ${mkDpclang "clang"} $out/bin/dpclang
    ln -s ${mkDpclang "clang++"} $out/bin/dpclang++
  '';
in
torch'.overrideAttrs (prevAttrs: {
  postPatch = prevAttrs.postPatch + ''
    if [[ "$(< third_party/xpu.txt)" != "${torch-xpu-ops-src.rev}" ]]; then
      echo "torch-xpu-ops-src.rev does not match third_party/xpu.txt ($(< third_party/xpu.txt))" >&2
      exit 1
    fi
    cp -r --no-preserve=mode ${torch-xpu-ops-src} third_party/torch-xpu-ops
    # caffe2/CMakeLists.txt clones torch-xpu-ops unless .git exists, then fetches and
    # checks out third_party/xpu.txt unless `git rev-parse HEAD` already matches it.
    # A stub repository whose detached HEAD is that commit skips both.
    mkdir -p third_party/torch-xpu-ops/.git/{objects,refs}
    echo ${torch-xpu-ops-src.rev} > third_party/torch-xpu-ops/.git/HEAD

    substituteInPlace third_party/torch-xpu-ops/cmake/SYCLTLA.cmake \
      --replace-fail "GIT_REPOSITORY https://github.com/intel/sycl-tla.git" "SOURCE_DIR ${sycl-tla-src}" \
      --replace-fail "GIT_TAG        v0.9" "" \
      --replace-fail "GIT_SHALLOW    OFF" ""

    substituteInPlace cmake/Modules/FindMKLDNN.cmake \
      --replace-fail "GIT_REPOSITORY https://github.com/uxlfoundation/oneDNN" "SOURCE_DIR ${onednn-xpu-src}" \
      --replace-fail "GIT_TAG v3.13.3" "" \
      --replace-fail 'set(DNNL_HOST_COMPILER "g++")' 'set(DNNL_HOST_COMPILER "${sycl-host-cxx}")'

    # The cc-wrapper treats `-fsycl-link` as a link and adds `-Wl,` flags, which the
    # SYCL offloading driver counts as extra inputs ("cannot specify -o when
    # generating multiple output files"). Device-link with the unwrapped compiler
    # instead. (--offload-new-driver would accept the flags, but its
    # clang-linker-wrapper ignores --offload-compress for SYCL and embeds the device
    # images uncompressed, ~3.4GB for arl-h alone.)
    substituteInPlace third_party/torch-xpu-ops/cmake/Modules/FindSYCL.cmake \
      --replace-fail 'COMMAND ''${CMAKE_SYCL_COMPILER_LAUNCHER} ''${SYCL_EXECUTABLE}' \
                     'COMMAND ''${CMAKE_SYCL_COMPILER_LAUNCHER} ${intel-llvm'.unwrapped}/bin/clang++'

    # Build AOT images only, without the spir64 JIT fallback.
    substituteInPlace third_party/torch-xpu-ops/cmake/BuildFlags.cmake \
      --replace-fail '-fsycl-targets=spir64_gen,spir64)' '-fsycl-targets=spir64_gen)'

    # PyTorch's -Werror=format also applies to the host pass of the SYCL-TLA kernels,
    # where sycl::ext::oneapi::experimental::printf forwards a non-literal format string.
    substituteInPlace third_party/torch-xpu-ops/cmake/BuildFlags.cmake \
      --replace-fail '-Wno-error=uninitialized)' '-Wno-error=uninitialized -Wno-error=format-security)'
  '';

  # The SYCL headers trip -Werror=format-security when compiled by the g++ host compiler
  # (sycl/ext/oneapi/experimental/builtins.hpp); torch-xpu-ops strips -Werror=format
  # for those sources, but cc-wrapper's hardening flags add it back.
  hardeningDisable = prevAttrs.hardeningDisable ++ [ "format" ];

  env = prevAttrs.env // {
    USE_XPU = setBool true;
    # Use the open-source DPC++ compiler (intel-llvm) instead of oneAPI's icx
    XPU_SYCL_COMPILER = "dpclang";
    TORCH_XPU_ARCH_LIST = lib.concatStringsSep "," xpuTargets;
    USE_ONEMKL_XPU = setBool false;
    USE_XCCL = setBool false;
    XPU_ENABLE_KINETO = setBool false;
    USE_SYCLTLA = setBool syclTlaSupport;
  };

  nativeBuildInputs = prevAttrs.nativeBuildInputs ++ [
    dpclang-wrapped
    # for the torch-xpu-ops commit check in caffe2/CMakeLists.txt
    gitMinimal
    # ocloc, for ahead-of-time compilation of the SYCL kernels
    intel-compute-runtime
  ];

  buildInputs = prevAttrs.buildInputs ++ [
    intel-llvm' # libsycl and sycl-dpcpp-*.pc
    level-zero
    # The SYCL headers include <CL/cl.h>, also in TUs compiled by g++
    opencl-headers
  ];

  # oneDNN dlopens libOpenCL.so.1 to create its GPU kernels, also when it runs on Level Zero.
  extraRunpaths = prevAttrs.extraRunpaths ++ [ "${lib.getLib ocl-icd}/lib" ];

  passthru = prevAttrs.passthru // {
    xpuSupport = true;
    gpuTargetString = lib.concatStringsSep "," xpuTargets;
    # CMake projects that use find_package(Torch) need these and XPU_SYCL_COMPILER=dpclang.
    intel-llvm = intel-llvm';
    dpclang = dpclang-wrapped;
    # The version comes from nixpkgs; the sources above have to match it.
    updateScript = null;
  };

  meta = prevAttrs.meta // {
    description = "PyTorch with Intel GPU (XPU) support";
    platforms = [ "x86_64-linux" ];
    # Takes too long to build in CI.
    hydraPlatforms = [ ];
    maintainers = [ lib.maintainers.skyesoss ];
  };
})
