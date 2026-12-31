{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchpatch,
  llvmPackages,
  mesa,
}:

# Mesa's Vulkan driver for Arm Mali GPUs with the geometry, tessellation and
# clipping features that the original lacks. Select it for one program through
# VK_DRIVER_FILES; it is not meant to replace the system's Mesa.
stdenv.mkDerivation (finalAttrs: {
  pname = "mali-panvk";
  version = "1.7.0-unstable-2026-12-16";

  src = fetchFromGitHub {
    owner = "JimVulkan";
    repo = "mali-panvk";
    rev = "f43437501d8cd8c0733327adaf87d818d86ce64b";
    hash = "sha256-077IBd/KwPKW/sSg2GgGZQ5fc9H9mxZhq3P7FpZJMIk=";
  };

  patches = [
    # https://github.com/JimVulkan/mali-panvk/pull/50, which also fixes the build
    # with GCC 14 and later.
    (fetchpatch {
      url = "https://github.com/JimVulkan/mali-panvk/compare/${finalAttrs.src.rev}...65b57f2fbfbd225972ca02153b429ed3f38e8b2a.diff";
      hash = "sha256-2JVqWbl4hMiKAkxqpQRlPid5L+WngMeYUjuHJZN5+rE=";
    })
    # Two commits of https://github.com/JimVulkan/mali-panvk/pull/53, which fix
    # wrong pixels.
    (fetchpatch {
      url = "https://github.com/JimVulkan/mali-panvk/commit/c03fd4cd1cbbe897b55a5a17db0419eaf8fc5db4.diff";
      hash = "sha256-Y4Bu9fTH1oyisFH7IRzVd69Q5TyXchkOShZ5idOoIC8=";
    })
    (fetchpatch {
      url = "https://github.com/JimVulkan/mali-panvk/commit/4df0dcbd256bf6e931179f00a006dda7b31e6721.diff";
      hash = "sha256-JFN0rTTEittHc9NS8pDIHh8YOJjSzvvn/oTmwZKS+DU=";
    })
    # https://gitlab.freedesktop.org/mesa/mesa/-/merge_requests/46331, of which
    # this fork is older.
    ./tiler-oom.patch
    # Upstream takes minutes to compile a shader that needs many spills.
    ./register-allocation.patch
    # Shaders of macOS guests take fewer instructions.
    ./robust-image-access.patch
    ./global-access-offsets.patch
    ./integer-conversions.patch
    # https://gitlab.freedesktop.org/mesa/mesa/-/merge_requests/47362, which
    # PANVK_DEBUG=pilot enables, and what it lacks.
    ./pilot-shaders.patch
    ./pilot-shaders-fixes.patch
    # Programs that link pipelines from libraries lose pixels, Direct3D 9 games
    # among them.
    ./clip-distances.patch
    # They also draw what other things cover.
    ./linked-overdraw.patch
    # Draws that leave out one of several render targets erase it.
    ./masked-attachments.patch
  ];

  # nixpkgs keeps Clang apart from LLVM.
  postPatch = ''
    substituteInPlace meson.build --replace-fail \
      "dep_llvm.get_variable(cmake : 'LLVM_LIBRARY_DIR', configtool: 'libdir')" \
      "'${lib.getLib llvmPackages.clang-unwrapped}/lib'"
  '';

  inherit (mesa) depsBuildBuild nativeBuildInputs buildInputs;
  strictDeps = true;

  # Meson looks for llvm-config, as it does for nixpkgs' Mesa.
  preConfigure = ''
    PATH=${lib.getDev llvmPackages.libllvm}/bin:$PATH
  '';

  mesonBuildType = "release";
  mesonAutoFeatures = "auto";
  mesonFlags = [
    (lib.mesonBool "b_ndebug" true)
    (lib.mesonOption "platforms" "x11,wayland")
    (lib.mesonOption "vulkan-drivers" "panfrost")
    (lib.mesonOption "gallium-drivers" "")
    (lib.mesonOption "vulkan-layers" "")
    (lib.mesonOption "tools" "")
    (lib.mesonOption "video-codecs" "")
    (lib.mesonEnable "llvm" true)
    (lib.mesonOption "mesa-clc" "enabled")
    (lib.mesonOption "precomp-compiler" "enabled")
    (lib.mesonBool "opengl" false)
    (lib.mesonEnable "gles1" false)
    (lib.mesonEnable "gles2" false)
    (lib.mesonOption "glx" "disabled")
    (lib.mesonEnable "egl" false)
    (lib.mesonEnable "gbm" false)
    (lib.mesonEnable "lmsensors" false)
    (lib.mesonEnable "valgrind" false)
    (lib.mesonEnable "libunwind" false)
    (lib.mesonEnable "android-libbacktrace" false)
  ];

  # No updateScript on purpose: the patches follow this revision, and a new one
  # has to be tried on the GPU first.
  meta = {
    description = "PanVK fork with geometry and tessellation shaders for Arm Mali GPUs";
    homepage = "https://github.com/JimVulkan/mali-panvk";
    license = lib.licenses.mit;
    sourceProvenance = with lib.sourceTypes; [ fromSource ];
    platforms = [ "aarch64-linux" ];
    maintainers = with lib.maintainers; [ codgician ];
  };
})
