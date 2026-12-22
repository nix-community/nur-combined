{ voice-studio }:
(voice-studio.override { xpuSupport = true; }).overrideAttrs (prevAttrs: {
  passthru = prevAttrs.passthru // {
    # Updated through voice-studio.
    updateScript = null;
  };

  meta = prevAttrs.meta // {
    # Building PyTorch takes too long for CI.
    hydraPlatforms = [ ];
  };
})
