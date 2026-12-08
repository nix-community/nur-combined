{ lib, fetchFromGitHub, llama-cpp, avx2Support ? true, maintainers }: let
    toshllm-version = "0.89.0";
    toshllm-hash = "sha256-2/Urib29rPiLHqmdnBUs1n51PIyA5LN+OTxvfbJFrqE=";
    llama-cpp-rev = "309dc3403ad7ce504ef0dec3d3cae079d08e0616";
    llama-cpp-hash = "sha256-wpG6j2jd4ZvnPVyOysL3+Kta9+qOE9RlrrBBvE2bb7Y=";
    llama-cpp-npmDepsHash = "sha256-tAQOTUDnP1Cc7KPDe9adp5RZPKq2QA/KK60AyZbXWKk=";
    
    toshllmSrc = fetchFromGitHub {
        owner = "engeldlgado";
        repo = "toshllm";
        tag = "v${toshllm-version}";
        sparseCheckout = [
            "scripts/build-engines.sh"
            "patches/llama"
        ];
        nonConeMode = true;
        hash = toshllm-hash;
    };
    llama-cpp' = llama-cpp.override {
        metalSupport = true;
        vulkanSupport = false;
    };
    llama-cpp'' = llama-cpp'.overrideAttrs (finalAttrs: old: {
        pname = "${lib.getName llama-cpp}-toshllm";
        version = toshllm-version;
        src = fetchFromGitHub {
            owner = "ggml-org";
            repo = "llama.cpp";
            rev = llama-cpp-rev;
            hash = llama-cpp-hash;
        };
        npmDepsHash = llama-cpp-npmDepsHash;
        npmDeps = old.npmDeps.overrideAttrs {
            inherit (finalAttrs) prePatch toshllmSrc;
        };
        npmRoot = "ui/apps/chat";
        inherit toshllmSrc;
        prePatch = (old.prePatch or "") + ''
            patches+=" $(find "$toshllmSrc/patches/llama" -name '*.patch' -print | \
                awk -F/ '{print $NF"\t"$0}' | sort | cut -f2-)"
        '';
        # Fix linker error when building ggml-metal.dylib:
        # Undefined symbols for architecture x86_64:
        #   "_ggml_backend_meta_pass_counter", referenced from:
        #       _ggml_metal_exchange_reduce in ggml-metal-context.m.o
        #       _tosh_mgpu_trace_report in ggml-metal-context.m.o
        postPatch = (old.postPatch or "") + ''
            substituteInPlace ggml/src/ggml-backend-meta.cpp --replace-fail \
                'extern "C" std::atomic<uint64_t> * ggml_backend_meta_pass_counter(void)' \
                'extern "C" GGML_API std::atomic<uint64_t> * ggml_backend_meta_pass_counter(void)'
            substituteInPlace ggml/src/ggml-metal/ggml-metal-context.m --replace-fail \
                'extern _Atomic uint64_t * ggml_backend_meta_pass_counter(void);' \
                'GGML_API _Atomic uint64_t * ggml_backend_meta_pass_counter(void);'
        '';
        cmakeFlags = builtins.filter (flag: !(lib.any (x: lib.hasInfix x flag) [
            "LLAMA_BUILD_NUMBER"
            "LLAMA_BUILD_COMMIT"
            "CMAKE_CXX_FLAGS"
        ])) (old.cmakeFlags or []) ++ [
            (lib.cmakeFeature "LLAMA_BUILD_NUMBER" "0")
            (lib.cmakeFeature "LLAMA_BUILD_COMMIT" (builtins.substring 0 7 llama-cpp-rev))
            (let
                myCXXFlags = "-DTOSH_VERSION=${finalAttrs.version}";
                oldCXXFlagsFlag = lib.findFirst (lib.hasInfix "CMAKE_CXX_FLAGS") null (old.cmakeFlags or []);
                newCXXFlagsFlag = if oldCXXFlagsFlag != null then "${oldCXXFlagsFlag} ${myCXXFlags}" else lib.cmakeFeature "CMAKE_CXX_FLAGS" myCXXFlags;
            in newCXXFlagsFlag)
            # Match ISA_FLAGS in `scripts/build-engines.sh`:
            (lib.cmakeBool "GGML_SSE42" avx2Support)
            (lib.cmakeBool "GGML_AVX" avx2Support)
            (lib.cmakeBool "GGML_AVX2" avx2Support)
            (lib.cmakeBool "GGML_FMA" avx2Support)
            (lib.cmakeBool "GGML_F16C" avx2Support)
            (lib.cmakeBool "GGML_BMI2" avx2Support)
            (lib.cmakeBool "GGML_AVX_VNNI" false)
            (lib.cmakeBool "GGML_AVX512" false)
        ];
        passthru = (old.passthru or {}) // {
            updateScript = ./update.sh;
            _pkgForUpdater = finalAttrs.finalPackage // {
                src = finalAttrs.toshllmSrc;
                llama-cpp-src = finalAttrs.src;
            };
        };
    });
    llama-cpp''' = lib.addMetaAttrs {
        description = lib.replaceStrings [") ("] ["; "] "${llama-cpp.meta.description or "llama-cpp"} (ToshLLM patched version, tuned for Intel Macs with AMD GPUs)";
        homepage = "https://toshllm.com/";
        license = lib.licenses.gpl3Plus; # ? Not sure if this applies to the engine patches, or just the GUI app, but should be a safe guess
        platforms = ["x86_64-darwin"];
        maintainers = [maintainers.Rhys-T];
    } llama-cpp'';
in llama-cpp'''
