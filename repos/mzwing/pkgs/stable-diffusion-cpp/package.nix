{
  lib,
  stdenv,
  buildPackages,
  fetchurl,
  fetchzip,
  runCommand,
  cmake,
  ninja,
  pkg-config,
  python3,
  autoAddDriverRunpath,
  openssl,
  libwebp,
  libwebm,
  libopus,
  fetchPnpmDeps,
  pnpmConfigHook,
  pnpm_10,
  nodejs,
  llvmPackages,
  apple-sdk,
  shaderc,
  vulkan-headers,
  vulkan-loader,
  spirv-headers,
  moltenvk,
  ocl-icd,
  opencl-headers,
  intel-oneapi-toolkit,
  level-zero,
  config ? {},
  pname ? "stable-diffusion-cpp",
  source,
  cudaSupport ? config.cudaSupport or false,
  cudaPackages,
  rocmSupport ? config.rocmSupport or false,
  rocmPackages,
  rocmGpuTargets ? (rocmPackages.clr.localGpuTargets or rocmPackages.clr.gpuTargets or []),
  vulkanSupport ? false,
  openclSupport ? false,
  syclSupport ? false,
  metalSupport ? stdenv.hostPlatform.isDarwin && !openclSupport && !syclSupport,
  accelerateSupport ? stdenv.hostPlatform.isDarwin,
  blasSupport ? false,
  blas,
  blasVendor ? null,
  rpcSupport ? false,
  nativeCpuSupport ? false,
  cpuIsa ? null,
  cpuArchDynamicDispatch ? (!nativeCpuSupport && cpuIsa == null && !syclSupport && !stdenv.hostPlatform.isStatic),
  ltoSupport ? false,
  openmpSupport ? true,
  kleidiaiSupport ? false,
  cpuRepackSupport ? true,
  cutlassSupport ? cudaSupport,
  cudaFaAllQuants ? false,
  cudaForceMmq ? false,
  cudaForceCublas ? false,
  cudaGraphsSupport ? false,
  cudaCompressionMode ? null,
  cudaArchitectures ? (cudaPackages.flags.cmakeCudaArchitecturesString or null),
  rocmHipblasltSupport ? rocmSupport,
  rocmMmqMfmaSupport ? true,
  webuiSupport ? true,
  opensslSupport ? true,
  webpSupport ? true,
  webmSupport ? webpSupport,
  opusSupport ? webmSupport,
  extraCmakeFlags ? [],
}: let
  inherit
    (lib)
    cmakeBool
    cmakeFeature
    optionals
    optionalString
    ;

  pins = builtins.fromJSON (builtins.readFile ./pins.json);

  fetchPinnedSubmodule = pin:
    fetchzip {
      inherit (pin) url hash;
      extension = "tar.gz";
    };

  ggmlSrc = fetchPinnedSubmodule pins.ggml;
  frontendSrc = fetchPinnedSubmodule pins.frontend;
  cutlassSrc = fetchPinnedSubmodule pins.cutlass;

  shadercArchives = lib.mapAttrs (_: archive: fetchurl archive) pins.shaderc;
  shadercSources = runCommand "ggml-vulkan-shaderc-sources" {} ''
    unpack() {
      mkdir -p "$2"
      tar -xzf "$1" --strip-components=1 -C "$2"
    }
    unpack ${shadercArchives.shaderc} "$out"
    unpack ${shadercArchives.glslang} "$out/third_party/glslang"
    unpack ${shadercArchives.spirv-tools} "$out/third_party/spirv-tools"
    unpack ${shadercArchives.spirv-headers} "$out/third_party/spirv-headers"
  '';

  # Cross-platform pnpm store hash refreshed by update-hashes
  pnpmDepsHash = "sha256-TvM5BQKjmEcqd4ixxD+F6jSfhPGZt1h7qep3Zt9L3DI=";

  effectiveStdenv =
    if cudaSupport
    then cudaPackages.backendStdenv
    else if syclSupport
    then intel-oneapi-toolkit.stdenv
    else stdenv;

  buildCc = buildPackages.stdenv.cc;
  sharedLibs = !effectiveStdenv.hostPlatform.isStatic;

  useGgmlBlas = blasSupport || (accelerateSupport && effectiveStdenv.hostPlatform.isDarwin);
  effectiveBlasVendor =
    if blasVendor != null
    then blasVendor
    else if blasSupport
    then
      (
        if lib.hasInfix "openblas" (lib.getName blas)
        then "OpenBLAS"
        else "Generic"
      )
    else "Apple";

  x86CpuIsaFlags = [
    "SSE42"
    "AVX"
    "F16C"
    "FMA"
    "AVX2"
    "BMI2"
    "AVX_VNNI"
    "AVX512"
    "AVX512_VBMI"
    "AVX512_VNNI"
    "AVX512_BF16"
    "AMX_TILE"
    "AMX_INT8"
  ];

  x86CpuIsaPresets = rec {
    x64 = [];
    sse42 = ["SSE42"];
    avx = sse42 ++ ["AVX"];
    avx2 =
      avx
      ++ [
        "F16C"
        "FMA"
        "AVX2"
        "BMI2"
      ];
    avx-vnni = avx2 ++ ["AVX_VNNI"];
    avx512 = avx2 ++ ["AVX512"];
    avx512-vnni =
      avx512
      ++ [
        "AVX512_VBMI"
        "AVX512_VNNI"
      ];
    avx512-bf16 = avx512-vnni ++ ["AVX512_BF16"];
    amx =
      avx512-bf16
      ++ [
        "AMX_TILE"
        "AMX_INT8"
      ];
  };

  x86IsaFlags =
    if cpuIsa != null && effectiveStdenv.hostPlatform.isx86_64
    then let
      selectedFlags =
        x86CpuIsaPresets.${cpuIsa}
          or (throw "stable-diffusion-cpp: unknown x86 cpuIsa '${cpuIsa}', expected one of: ${lib.concatStringsSep ", " (builtins.attrNames x86CpuIsaPresets)}");
    in
      map (flag: cmakeBool "GGML_${flag}" (builtins.elem flag selectedFlags)) x86CpuIsaFlags
    else [];

  buildCommit = lib.last (lib.splitString "-" source.version);

  activeBackends =
    optionals cudaSupport ["CUDA"]
    ++ optionals rocmSupport ["ROCm"]
    ++ optionals syclSupport ["SYCL"]
    ++ optionals vulkanSupport ["Vulkan"]
    ++ optionals openclSupport ["OpenCL"]
    ++ optionals blasSupport ["BLAS"];

  backendSummary =
    if activeBackends == []
    then ""
    else " (${lib.concatStringsSep ", " activeBackends})";
in
  effectiveStdenv.mkDerivation (
    {
      inherit pname;
      inherit (source) src version;

      strictDeps = true;
      __structuredAttrs = true;

      outputs = [
        "out"
        "dev"
      ];

      # Local-ISA (-march=native) binaries are not portable across cache consumers
      preferLocalBuild = nativeCpuSupport;

      nativeBuildInputs =
        [
          cmake
          ninja
          pkg-config
        ]
        ++ optionals cudaSupport [
          cudaPackages.cuda_nvcc
          autoAddDriverRunpath
        ]
        # sd.cpp compiles its own Vulkan shaders with glslc, while ggml-vulkan's shaderc subbuild requires Python
        ++ optionals vulkanSupport [
          shaderc
        ]
        ++ optionals (vulkanSupport || openclSupport) [
          python3
        ]
        ++ optionals webuiSupport [
          nodejs
          pnpm_10
          pnpmConfigHook
        ];

      depsBuildBuild = optionals (effectiveStdenv.buildPlatform != effectiveStdenv.hostPlatform) [
        buildCc
      ];

      buildInputs =
        optionals cudaSupport (
          with cudaPackages; [
            cccl
            cuda_cudart
            cuda_nvml_dev
            libcublas
          ]
        )
        ++ optionals rocmSupport (
          with rocmPackages;
            [
              clr
              hipblas
              rocblas
            ]
            ++ lib.optional rocmHipblasltSupport rocmPackages.hipblaslt
        )
        ++ optionals vulkanSupport (
          [
            spirv-headers
            vulkan-headers
            vulkan-loader
          ]
          ++ optionals effectiveStdenv.hostPlatform.isDarwin [
            moltenvk
          ]
        )
        ++ optionals openclSupport [
          ocl-icd
          opencl-headers
        ]
        ++ optionals syclSupport [
          intel-oneapi-toolkit
          level-zero
        ]
        ++ optionals blasSupport [
          blas
        ]
        ++ optionals metalSupport [
          apple-sdk
        ]
        ++ optionals (openmpSupport && effectiveStdenv.hostPlatform.isDarwin) [
          llvmPackages.openmp
        ]
        ++ optionals opensslSupport [
          openssl
        ]
        ++ optionals webpSupport [
          libwebp
        ]
        ++ optionals webmSupport [
          libwebm
        ]
        ++ optionals opusSupport [
          libopus
        ];

      # Fortify adds __memcpy_chk references that the SYCL device compiler rejects
      hardeningDisable = optionals syclSupport [
        "fortify"
        "fortify3"
      ];

      postPatch =
        ''
          substituteInPlace CMakeLists.txt \
            --replace-fail \
              "pkg_check_modules(WebM REQUIRED IMPORTED_TARGET GLOBAL libwebm)" \
              "pkg_check_modules(WebM IMPORTED_TARGET GLOBAL libwebm)"
        ''
        + optionalString webuiSupport ''
          rm -rf examples/server/frontend
          cp -r ${frontendSrc} examples/server/frontend
          chmod -R u+w examples/server/frontend
        '';

      # Generate gen_index_html.h before cmakeConfigurePhase enters build/ and hide pnpm so CMake uses the prebuilt header instead of running online install
      preConfigure = optionalString webuiSupport ''
        pnpmConfigHook
        pnpm --dir "$pnpmRoot" run build
        pnpm --dir "$pnpmRoot" run build:header

        cleanedPath=""
        IFS=: read -ra pathEntries <<< "$PATH"
        for entry in "''${pathEntries[@]}"; do
          if [[ "$entry" != "${lib.getBin pnpm_10}/bin" ]]; then
            cleanedPath="''${cleanedPath:+''${cleanedPath}:}$entry"
          fi
        done
        export PATH="$cleanedPath"
      '';

      cmakeFlags =
        [
          (cmakeBool "SD_BUILD_EXAMPLES" true)
          # Both flags must agree because CMakeLists.txt resets BUILD_SHARED_LIBS to OFF when SD_BUILD_SHARED_GGML_LIB is OFF
          (cmakeBool "SD_BUILD_SHARED_LIBS" sharedLibs)
          (cmakeBool "SD_BUILD_SHARED_GGML_LIB" sharedLibs)
          (cmakeBool "SD_USE_SYSTEM_GGML" false)
          (cmakeBool "SD_USE_UPSTREAM_GGML" false)
          (cmakeFeature "SD_GGML_SOURCE_DIR" "${ggmlSrc}")
          (cmakeFeature "SDCPP_BUILD_VERSION" source.rev)
          (cmakeFeature "SDCPP_BUILD_COMMIT" buildCommit)
          (cmakeBool "GGML_CCACHE" false)
          (cmakeBool "GGML_NATIVE" nativeCpuSupport)
          (cmakeBool "GGML_LTO" ltoSupport)
          (cmakeBool "GGML_OPENMP" openmpSupport)
          (cmakeBool "GGML_CPU_REPACK" cpuRepackSupport)
          (cmakeBool "GGML_CPU_KLEIDIAI" kleidiaiSupport)
          (cmakeBool "GGML_ACCELERATE" accelerateSupport)
          (cmakeBool "GGML_BLAS" useGgmlBlas)
          (cmakeBool "SD_CUDA" cudaSupport)
          (cmakeBool "SD_HIPBLAS" rocmSupport)
          (cmakeBool "SD_METAL" metalSupport)
          (cmakeBool "SD_VULKAN" vulkanSupport)
          (cmakeBool "SD_OPENCL" openclSupport)
          (cmakeBool "SD_SYCL" syclSupport)
          (cmakeBool "SD_RPC" rpcSupport)
          (cmakeBool "SD_OPENSSL" opensslSupport)
          (cmakeBool "SD_BUILD_BORINGSSL" false)
          (cmakeBool "SD_WEBP" webpSupport)
          (cmakeBool "SD_USE_SYSTEM_WEBP" webpSupport)
          (cmakeBool "SD_WEBM" webmSupport)
          (cmakeBool "SD_USE_SYSTEM_WEBM" webmSupport)
          (cmakeBool "SD_OPUS" opusSupport)
          (cmakeBool "SD_USE_SYSTEM_OPUS" opusSupport)
          (cmakeBool "SD_SERVER_BUILD_FRONTEND" webuiSupport)
        ]
        ++ optionals vulkanSupport [
          (cmakeFeature "GGML_VULKAN_SHADERC_SOURCE_DIR" "${shadercSources}")
        ]
        ++ optionals useGgmlBlas [
          (cmakeFeature "GGML_BLAS_VENDOR" effectiveBlasVendor)
        ]
        ++ optionals metalSupport [
          (cmakeBool "GGML_METAL_EMBED_LIBRARY" true)
        ]
        ++ optionals cpuArchDynamicDispatch [
          # Install dynamic CPU and accelerator backend plugins into $out/lib alongside libggml so runtime dispatch finds them without wrapper scripts
          (cmakeBool "GGML_BACKEND_DL" true)
          (cmakeBool "GGML_CPU_ALL_VARIANTS" true)
          (cmakeFeature "GGML_BACKEND_DIR" "${placeholder "out"}/lib")
        ]
        ++ x86IsaFlags
        ++ optionals (cpuIsa != null && effectiveStdenv.hostPlatform.isAarch64) [
          (cmakeFeature "GGML_CPU_ARM_ARCH" (toString cpuIsa))
        ]
        ++ optionals cudaSupport (
          [
            (cmakeFeature "SD_CUDA_CUTLASS_PATH" (
              if cutlassSupport
              then "${cutlassSrc}"
              else ""
            ))
            (cmakeBool "GGML_CUDA_FA_ALL_QUANTS" cudaFaAllQuants)
            (cmakeBool "GGML_CUDA_FORCE_MMQ" cudaForceMmq)
            (cmakeBool "GGML_CUDA_FORCE_CUBLAS" cudaForceCublas)
            (cmakeBool "GGML_CUDA_GRAPHS" cudaGraphsSupport)
          ]
          ++ optionals (cudaCompressionMode != null) [
            (cmakeFeature "GGML_CUDA_COMPRESSION_MODE" (toString cudaCompressionMode))
          ]
          ++ optionals (cudaArchitectures != null) [
            (cmakeFeature "CMAKE_CUDA_ARCHITECTURES" (toString cudaArchitectures))
          ]
        )
        ++ optionals rocmSupport (
          [
            (cmakeFeature "CMAKE_HIP_COMPILER" "${rocmPackages.clr.hipClangPath}/clang++")
            (cmakeBool "GGML_HIP_MMQ_MFMA" rocmMmqMfmaSupport)
          ]
          ++ optionals (rocmGpuTargets != []) [
            (cmakeFeature "CMAKE_HIP_ARCHITECTURES" (lib.concatStringsSep ";" rocmGpuTargets))
          ]
        )
        ++ optionals (effectiveStdenv.buildPlatform != effectiveStdenv.hostPlatform) [
          (cmakeFeature "HOST_C_COMPILER" (lib.getExe' buildCc "${buildCc.targetPrefix}cc"))
          (cmakeFeature "HOST_CXX_COMPILER" (lib.getExe' buildCc "${buildCc.targetPrefix}c++"))
        ]
        ++ extraCmakeFlags;

      postInstall = ''
        install -Dm644 ../LICENSE ../README.md -t $out/share/doc/${pname}
      '';

      # GPU driver runtimes and oneAPI device runtimes are absent inside the build sandbox
      doInstallCheck = !(cudaSupport || rocmSupport || syclSupport) && effectiveStdenv.buildPlatform.canExecute effectiveStdenv.hostPlatform;
      installCheckPhase = ''
        runHook preInstallCheck

        test -x $out/bin/sd-cli
        test -x $out/bin/sd-server

        expectedVersion="stable-diffusion.cpp version ${source.rev}, commit ${buildCommit}"
        $out/bin/sd-cli --version | grep -Fx "$expectedVersion"
        $out/bin/sd-server --version | grep -Fx "$expectedVersion"

        $out/bin/sd-cli --help >/dev/null
        $out/bin/sd-server --help >/dev/null

        test -f $out/share/doc/${pname}/LICENSE
        test -f $out/share/doc/${pname}/README.md

        runHook postInstallCheck
      '';

      meta = {
        description = "Diffusion model inference in pure C/C++${backendSummary}";
        homepage = "https://github.com/leejet/stable-diffusion.cpp";
        changelog = "https://github.com/leejet/stable-diffusion.cpp/releases/tag/${source.rev}";
        license =
          if cudaSupport
          then [
            lib.licenses.mit
            lib.licenses.unfreeRedistributable
          ]
          else if syclSupport
          then [
            lib.licenses.mit
            (lib.licenses.WITH lib.licenses.asl20 lib.licenses.llvm-exception)
          ]
          else lib.licenses.mit;
        mainProgram = "sd-cli";
        maintainers = [
          {
            name = "mzwing";
          }
        ];
        platforms = [
          "x86_64-linux"
          "aarch64-linux"
          "aarch64-darwin"
        ];
        badPlatforms =
          optionals (cudaSupport || rocmSupport || openclSupport || syclSupport) lib.platforms.darwin
          ++ optionals (rocmSupport || syclSupport) [
            "aarch64-linux"
          ];
        broken =
          (metalSupport && !effectiveStdenv.hostPlatform.isDarwin)
          || (accelerateSupport && !effectiveStdenv.hostPlatform.isDarwin)
          || (cudaSupport && syclSupport)
          || (nativeCpuSupport && cpuIsa != null)
          || (cpuArchDynamicDispatch && (nativeCpuSupport || cpuIsa != null || effectiveStdenv.hostPlatform.isStatic))
          || (cudaForceMmq && cudaForceCublas)
          || (webmSupport && !webpSupport)
          || (opusSupport && !webmSupport);
      };
    }
    // lib.optionalAttrs webuiSupport {
      # Keep pnpmDeps on the top-level derivation with a variant-independent pname so nix-update and variants share one FOD hash
      pnpmDeps = fetchPnpmDeps {
        pname = "stable-diffusion-cpp-webui";
        version = pins.frontend.rev;
        src = frontendSrc;
        pnpm = pnpm_10;
        fetcherVersion = 5;
        hash = pnpmDepsHash;
      };
      pnpmRoot = "examples/server/frontend";
      dontPnpmConfigure = true;
    }
  )
