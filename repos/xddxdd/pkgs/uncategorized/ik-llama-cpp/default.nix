{
  lib,
  autoAddDriverRunpath,
  avx2Support ? false,
  avxSupport ? false,
  cmake,
  cudaPackages ? { },
  cudaSupport ? false,
  fetchFromGitHub,
  ninja,
  stdenv,
  unstableGitUpdater,
}:

let
  version = "0-unstable-2026-12-10";
  rev = "b4d02540d1c7850c35e32f4e93f3ada9a58680f8";
  hash = "sha256-vDLsu9OLDgP3vzkPtZSeaJtcDBjvqU8iklv84W/B3GA=";

  effectiveStdenv = if cudaSupport then cudaPackages.backendStdenv else stdenv;
in
effectiveStdenv.mkDerivation (finalAttrs: {
  pname = "ik-llama-cpp";

  __structuredAttrs = true;
  strictDeps = true;

  inherit version;
  src = fetchFromGitHub {
    owner = "ikawrakow";
    repo = "ik_llama.cpp";
    inherit rev hash;
  };

  nativeBuildInputs = [
    cmake
    ninja
  ]
  ++ lib.optionals cudaSupport [
    cudaPackages.cuda_nvcc
    autoAddDriverRunpath
  ];

  buildInputs = lib.optionals cudaSupport (
    with cudaPackages;
    [
      cccl
      cuda_cudart
      libcublas
    ]
  );

  doCheck = false;

  cmakeFlags = [
    (lib.cmakeBool "GGML_NATIVE" false)
    (lib.cmakeBool "GGML_RPC" false)
    (lib.cmakeBool "LLAMA_BUILD_TESTS" false)
    (lib.cmakeBool "LLAMA_BUILD_SERVER" true)
    (lib.cmakeBool "GGML_CUDA" cudaSupport)
  ]
  ++ lib.optionals avxSupport [
    (lib.cmakeBool "GGML_AVX" true)
  ]
  ++ lib.optionals avx2Support [
    (lib.cmakeBool "GGML_AVX2" true)
    (lib.cmakeBool "GGML_FMA" true)
    (lib.cmakeBool "GGML_F16C" true)
  ]
  ++ lib.optionals cudaSupport [
    (lib.cmakeFeature "CMAKE_CUDA_ARCHITECTURES" cudaPackages.flags.cmakeCudaArchitecturesString)
    (lib.cmakeFeature "CMAKE_SHARED_LINKER_FLAGS" "-Wl,-T,${./cuda-fatbin.ld}")
  ];

  passthru.updateScript = unstableGitUpdater {
    url = "https://github.com/ikawrakow/ik_llama.cpp";
    hardcodeZeroVersion = true;
    shallowClone = false;
  };

  meta = {
    description = "High-performance llama.cpp fork with optimized i-quantization kernels";
    homepage = "https://github.com/ikawrakow/ik_llama.cpp";
    license = lib.licenses.mit;
    mainProgram = "llama-cli";
    maintainers = with lib.maintainers; [ xddxdd ];
    platforms = lib.platforms.unix;
  }
  // lib.optionalAttrs cudaSupport {
    badPlatforms = lib.platforms.darwin;
  };
})
