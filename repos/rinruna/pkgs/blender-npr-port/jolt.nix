# Jolt Physics, pinned to the version Blender's build environment uses.
# Blender only needs the CPU backend; Vulkan shader tooling is enabled on
# x86_64 Linux to match Blender's build, and skipped elsewhere.
{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  directx-shader-compiler,
  shaderc,
  symlinkJoin,
  vulkan-headers,
  vulkan-loader,
}:

let
  # Blender only needs Jolt's CPU physics. Vulkan shader tooling is available
  # on x86_64 Linux, but not worth pulling in for the portable builds.
  useVulkan = stdenv.hostPlatform.isLinux && stdenv.hostPlatform.isx86_64;
in
stdenv.mkDerivation (finalAttrs: {
  pname = "jolt-physics";
  version = (lib.importJSON ./deps-info.json).jolt.version;

  src = fetchFromGitHub {
    owner = "jrouwe";
    repo = "JoltPhysics";
    tag = "v${finalAttrs.version}";
    hash = (lib.importJSON ./deps-info.json).jolt.hash;
  };

  # Jolt keeps its CMake project in Build/.
  cmakeDir = "../Build";

  nativeBuildInputs = [
    cmake
  ]
  ++ lib.optionals useVulkan [
    # Jolt derives the dxc path from glslc's location, so keep both in one bin dir.
    (symlinkJoin {
      name = "vulkan-shader-tools";
      paths = [
        shaderc.bin
        directx-shader-compiler
      ];
    })
  ];
  buildInputs = lib.optionals useVulkan [
    vulkan-headers
    vulkan-loader
  ];

  cmakeFlags = [
    (lib.cmakeBool "JPH_BUILD_SHARED_LIBS" true)
    (lib.cmakeBool "DOUBLE_PRECISION" true)
    (lib.cmakeBool "CROSS_PLATFORM_DETERMINISTIC" true)
    (lib.cmakeBool "JPH_USE_VK" useVulkan)
    # Blender does not use Jolt's Metal compute backend.
    (lib.cmakeBool "JPH_USE_MTL" false)

    # Only the library is needed, not the samples or tests.
    (lib.cmakeBool "TARGET_HELLO_WORLD" false)
    (lib.cmakeBool "TARGET_PERFORMANCE_TEST" false)
    (lib.cmakeBool "TARGET_SAMPLES" false)
    (lib.cmakeBool "TARGET_UNIT_TESTS" false)
    (lib.cmakeBool "TARGET_VIEWER" false)
  ]
  ++ lib.optionals stdenv.hostPlatform.isx86_64 [
    # These switches are x86-only. Jolt's ARM64 path uses NEON automatically.
    # AVX2 is enabled for local performance; AVX512 stays off for compatibility.
    (lib.cmakeBool "USE_SSE4_1" true)
    (lib.cmakeBool "USE_SSE4_2" true)
    (lib.cmakeBool "USE_AVX" true)
    (lib.cmakeBool "USE_AVX2" true)
    (lib.cmakeBool "USE_AVX512" false)
    (lib.cmakeBool "USE_LZCNT" false)
    (lib.cmakeBool "USE_TZCNT" false)
    (lib.cmakeBool "USE_F16C" false)
    (lib.cmakeBool "USE_FMADD" false)
  ]
  ++ lib.optionals stdenv.hostPlatform.isDarwin [
    # Keep the library the same architecture as the rest of the closure.
    (lib.cmakeFeature "CMAKE_OSX_ARCHITECTURES" stdenv.hostPlatform.darwinArch)
    (lib.cmakeFeature "CMAKE_OSX_DEPLOYMENT_TARGET" stdenv.hostPlatform.darwinMinVersion)
  ];

  meta = {
    description = "Jolt Physics engine, built with Blender's options";
    homepage = "https://github.com/jrouwe/JoltPhysics";
    license = lib.licenses.mit;
    platforms = lib.platforms.unix;
  };
})
