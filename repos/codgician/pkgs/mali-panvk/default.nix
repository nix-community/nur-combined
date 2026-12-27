{
  lib,
  stdenv,
  fetchFromGitHub,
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
    # nixpkgs keeps clang apart from LLVM; its Mesa carries the same option.
    ./clang-libdir.patch
    # https://github.com/JimVulkan/mali-panvk/pull/50 at 65b57f2f; also fixes
    # the build with GCC 14 and later.
    ./geometry-shaders.patch
    # Two commits of https://github.com/JimVulkan/mali-panvk/pull/53, c03fd4cd
    # and 4df0dcbd, which fix wrong pixels.
    ./input-attachments.patch
    ./fragment-descriptors.patch
    # https://gitlab.freedesktop.org/mesa/mesa/-/merge_requests/46331
    ./tiler-oom.patch
  ];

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
    (lib.mesonOption "clang-libdir" "${lib.getLib llvmPackages.clang-unwrapped}/lib")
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
