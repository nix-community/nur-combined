{
  llama-cpp,
  nix-update-script,
  # vulkanSupport ? false,  # you may want to `override` this to `true`
  ...
}@callArgs:
let
  llama-cpp' = llama-cpp.override (
    removeAttrs callArgs [
      # "lib"
      "llama-cpp"
      "nix-update-script"
    ]
  );
in
llama-cpp'.overrideAttrs (
  finalAttrs: prevAttrs: {
    version = "12872";
    src = prevAttrs.src.override {
      tag = "b${finalAttrs.version}";
      hash = "sha256-Ih1QA35bTf9Jz5ZV56N6dCt1Jd2X3bF06mJOVrquLhE=";
    };
    npmRoot = "ui/lib/ui";
    makeCacheWritable = true;
    npmDepsHash = "sha256-lKvSNPTG1Mh0Z+zC4yKhS/spZH+oz4BnznwhCqhrREE=";

    passthru = (prevAttrs.passthru or { }) // {
      updateScript = nix-update-script { };
    };
  }
)
