{stable-diffusion-cpp, ...} @ args:
stable-diffusion-cpp.override (
  {
    pname = "stable-diffusion-cpp-blas";
    blasSupport = true;
  }
  // removeAttrs args ["stable-diffusion-cpp"]
)
