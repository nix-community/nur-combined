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
    version = "13023";
    src = prevAttrs.src.override {
      tag = "b${finalAttrs.version}";
      hash = "sha256-wKeYp/P2k30/z4ZYhOrYg8z73XR4qEoBlBgOUXobIY0=";
    };
    npmRoot = "ui/lib/ui";
    makeCacheWritable = true;
    npmDepsHash = "sha256-QtlMC9hCg/FG6oy5r5vwZKudJuLi1VoBuWnwHT86uEI=";

    passthru = (prevAttrs.passthru or { }) // {
      updateScript = nix-update-script { };
    };
  }
)
