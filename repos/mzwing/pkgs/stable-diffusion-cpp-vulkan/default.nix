{stable-diffusion-cpp, ...} @ args:
stable-diffusion-cpp.override (
  {
    pname = "stable-diffusion-cpp-vulkan";
    vulkanSupport = true;
  }
  // removeAttrs args ["stable-diffusion-cpp"]
)
