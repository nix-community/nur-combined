{ interactive-html-bom }:

interactive-html-bom.overrideAttrs (old: {
  # Upstream's pyproject.toml names the distribution `InteractiveHtmlBom`
  # (normalized: `interactivehtmlbom`), while nixpkgs sets
  # `pname = "interactive-html-bom"`, causing `pythonMetadataCheckPhase` to
  # fail with `No package metadata was found for interactive-html-bom`.
  dontCheckPythonMetadata = true;
  passthru = builtins.removeAttrs (old.passthru or { }) [ "updateScript" ];
})
