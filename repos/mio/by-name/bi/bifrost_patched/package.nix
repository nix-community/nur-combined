{
  lib,
  nixpkgs_pkgs,
}:

# nixpkgs' bifrost is the maximhq LLM gateway (not this repo's zacharee
# Bifrost firmware downloader). Only `meta.platforms` excludes Darwin; the Go
# build, the embedded web UI and the cgo sqlite driver all support macOS.
nixpkgs_pkgs.bifrost.overrideAttrs (old: {
  meta = (old.meta or { }) // {
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
  };

  # The base package comes from nixpkgs; its update script would point at this
  # repo's unrelated `bifrost` attribute.
  passthru = builtins.removeAttrs (old.passthru or { }) [ "updateScript" ];
})
