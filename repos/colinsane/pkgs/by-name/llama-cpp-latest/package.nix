{
  llama-cpp,
  nix-update-script,
  # vulkanSupport ? false,  # you may want to `override` this to `true`
  ...
}@callArgs:
let
  callArgs' = removeAttrs callArgs [
    # "lib"
    "llama-cpp"
    "nix-update-script"
  ];
  mkOverridable =
    llama:
    (llama.overrideAttrs (prevAttrs: {
      passthru = (prevAttrs.passthru or { }) // {
        # this `llama` has allready had its `overrideAttrs` called.
        withVulkan = mkOverridable (llama.override { vulkanSupport = true; });
      };
    }))
    // {
      overrideAttrs = arg: mkOverridable (llama.overrideAttrs arg);
    };
  llama-cpp' = mkOverridable (llama-cpp.override callArgs');
in
llama-cpp'.overrideAttrs (
  finalAttrs: prevAttrs: {
    version = "13894";
    src = prevAttrs.src.override {
      tag = "b${finalAttrs.version}";
      hash = "sha256-c2TGX0UPOaA48PrOt4UV6O09HY9fQnmoSaXqQ6zxmyY=";
    };
    npmRoot = "ui/lib/ui";
    makeCacheWritable = true;
    npmDepsHash = "sha256-WEW1oqS2R6Dol+UVia2JZGZgz0IkV1FaocIDqCr/cYs=";

    passthru = (prevAttrs.passthru or { }) // {
      updateScript = nix-update-script { };
    };
  }
)
