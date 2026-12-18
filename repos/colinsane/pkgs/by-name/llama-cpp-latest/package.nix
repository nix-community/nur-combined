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
    version = "13156";
    src = prevAttrs.src.override {
      tag = "b${finalAttrs.version}";
      hash = "sha256-0m1Zp+7RWuFQp0xDXkP5QEuKgAyHTJRaY++BBFnVudA=";
    };
    npmRoot = "ui/lib/ui";
    makeCacheWritable = true;
    npmDepsHash = "sha256-rvnRe6E/9uQJqTTixXIdNAktT8YvHeLzanKUWgPPgEw=";

    passthru = (prevAttrs.passthru or { }) // {
      updateScript = nix-update-script { };
    };
  }
)
