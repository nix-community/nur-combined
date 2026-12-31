##########################################################################
#                                                                        #
#  This file is part of the elzorrorebelde/nur project                   #
#                                                                        #
#  Copyright (C) 2026 Jorge Javier Araya Navarro                        #
#                                                                        #
#  SPDX-License-Identifier: MIT                                          #
#                                                                        #
##########################################################################

{
  lib,
  stdenv,
  openssl,

  fetchFromGitHub,
  fetchurl,
  cmake,
  ninja,
  flex,
  bison,
  pkg-config,
  autoPatchelfHook,
}:

let
  version = "0.6.6-RC1";

  # The LLVM version and its sentinel revision are hardcoded in
  # modules/dasLLVM/CMakeLists.txt of this tag. Keeping them in sync avoids
  # CMake trying to download the prebuilt during configure.
  llvmVersion = "22.1.5";
  llvmSentinel = "${llvmVersion}-r4";

  # libhv is fetched by an ExternalProject step in modules/dasHV; feed it from
  # the Nix store instead of letting CMake download it in the sandbox.
  libhv = fetchurl {
    url = "https://github.com/ithewei/libhv/archive/303f50c7b23f250c5b620d92c04b41060e1701c2.tar.gz";
    sha256 = "43f425dae61d060913c5ce280c9776dfb98c61bb965a38c5a38d4788a7295201";
  };

  # Prebuilt LLVM shipped by upstream, one per Linux architecture.
  llvmPrebuilt = fetchurl (
    if stdenv.hostPlatform.isAarch64 then
      {
        url = "https://github.com/GaijinEntertainment/daScript/releases/download/llvm-v${llvmVersion}/linux_arm64_llvm.tar.gz";
        sha256 = "7d1580db4e6f0927b7c79bddc5e403cb4d1575767e00f4d5a23f77fa38be49cf";
      }
    else
      {
        url = "https://github.com/GaijinEntertainment/daScript/releases/download/llvm-v${llvmVersion}/linux_64_llvm.tar.gz";
        sha256 = "66cb1e970004fdae57513eecb16a311932e74bcbaa0f05bcc8b8acf457b82d6e";
      }
  );
in
stdenv.mkDerivation {
  pname = "daslang";
  inherit version;

  src = fetchFromGitHub {
    owner = "GaijinEntertainment";
    repo = "daScript";
    tag = "v${version}";
    hash = "sha256-pC6Vv3BPfMcDNaR2KYcF6afwcIa3SBJymWg4KotXtcM=";
  };

  # Upstream's standalone_06_full_runtime example fails to link; don't let it
  # abort the rest of the build (the SDK targets build fine).
  ninjaFlags = [ "-k" "0" ];

  nativeBuildInputs = [
    cmake
    ninja
    flex
    bison
    pkg-config
    autoPatchelfHook
  ];

  # The prebuilt LLVM.dll is dlopen'ed from the SDK root's lib/ directory and
  # needs standard C++ runtime libraries from the Nix store.
  buildInputs = [
    stdenv.cc.cc.lib
    # dasHV (enabled so watchdog is built) requires OpenSSL.
    openssl
  ];

  # dasLLVM expects lib/LLVM.dll + lib/LLVM.dll.version at the source root.
  # Seeding them means DAS_LLVM_REFETCH stays FALSE and CMake does not run
  # find_package(LLVM) nor try to download anything.
  postPatch = ''
    # GCC 16 trips -Werror=uninitialized in the bundled pugixml; drop -Werror.
    substituteInPlace CMakeCommon.txt --replace-fail '-Werror' ""

    # Skip tests-cpp/big: its runtime-only targets fail to link upstream
    # (ast_file_access.cpp is only in the compiler lib). Keep test-small around
    # because other CMakeLists add dependencies on it.
    substituteInPlace tests-cpp/CMakeLists.txt \
      --replace-fail \
        'file(GLOB BIG_CMAKELISTS CONFIGURE_DEPENDS big/*/CMakeLists.txt)' \
        'set(BIG_CMAKELISTS "")'

    # watchdog (LSP/DAP) references TextFileInfo from ast_file_access.cpp,
    # which upstream only compiles into the compiler lib.
    sed -i '99i target_sources(watchdog PRIVATE ''${PROJECT_SOURCE_DIR}/src/ast/ast_file_access.cpp)' utils/CMakeLists.txt

    # Standalone AOT examples are not part of the SDK and need the full
    # compiler lib; skip building them (watchdog comes from utils/).
    substituteInPlace CMakeLists.txt \
      --replace-fail 'add_subdirectory(examples/standalone)' '# add_subdirectory(examples/standalone)'

    # dasHV's ExternalProject tries to download libhv; point it at the store.
    substituteInPlace modules/dasHV/CMakeLists.txt \
      --replace-fail \
        'URL https://github.com/ithewei/libhv/archive/303f50c7b23f250c5b620d92c04b41060e1701c2.tar.gz' \
        'URL ${libhv}'
  '';

  preConfigure = ''
    mkdir -p lib
    tar -xzf ${llvmPrebuilt} -C lib LLVM.dll
    chmod +x lib/LLVM.dll
    echo "${llvmSentinel}" > lib/LLVM.dll.version
  '';

  cmakeFlags = [
    "-DCMAKE_BUILD_TYPE=Release"
    "-DDAS_LLVM_DISABLED=OFF"
    "-DDAS_TESTS_DISABLED=ON"
    "-DDAS_BUILD_DOCUMENTATION=OFF"
    "-DDAS_LINKER_ICF=OFF"
    "-DDAS_LINKER_GC_SECTIONS=OFF"
    "-DDAS_AVX2_FMA=${if stdenv.hostPlatform.isx86_64 then "ON" else "OFF"}"
    "-DDAS_PACK_RELATIVE_RELOCS=ON"
    # Heavy optional modules not needed by the SDK / LSP / DAP / MCP.
    "-DDAS_CUDA_DISABLED=ON"
    "-DDAS_GLFW_DISABLED=ON"
    "-DDAS_IMGUI_DISABLED=ON"
    "-DDAS_VULKAN_DISABLED=ON"
    "-DDAS_AUDIO_DISABLED=ON"
    "-DDAS_MESHOPTIMIZER_DISABLED=ON"
    "-DDAS_SMT_DISABLED=ON"
  ];

  # The SDK tools (daslang, watchdog, lint, daspkg, ...) locate daslib/,
  # utils/ and lib/ relative to the executable; keep the upstream layout.
  postInstall = ''
    # Upstream installs a .desktop entry and icon; not useful from the store.
    rm -rf "$out/share/applications" "$out/share/icons" || true
    # Build artifacts leaked into the example sources by the build; drop them.
    find "$out/examples" -type d -name _out -prune -exec rm -rf {} + || true
  '';

  meta = with lib; {
    description = "daslang programming language SDK with LSP, DAP and MCP tooling";
    homepage = "https://github.com/GaijinEntertainment/daScript";
    changelog = "https://github.com/GaijinEntertainment/daScript/releases/tag/v${version}";
    license = licenses.bsd3;
    maintainers = with maintainers; [ elzorrorebelde ];
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    mainProgram = "daslang";
  };
}
