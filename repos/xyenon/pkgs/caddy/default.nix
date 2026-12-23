{
  caddy,
  lib,
  sources,
}:

let
  pluginSources = lib.filterAttrs (_n: v: (v.isCaddyPlugin or null) == "true") sources;
  plugins = lib.mapAttrsToList (
    _n: v: "${v.moduleName}@v0.0.0-${v.date}-${lib.substring 0 12 v.version}"
  ) pluginSources;
in
(caddy.withPlugins {
  inherit plugins;
  hash = "sha256-6tQVwBVN6HuvxXG3Tb9slQF3wYA/hL2NPjVRwZH2S/s=";
}).overrideAttrs
  (prev: {
    src = prev.src.overrideAttrs {
      postFixup = ''
        sed -i '/^go /d' $out/go.mod
      '';
    };

    # nixpkgs supplies the Caddy version. The plugin source has no release URL.
    passthru = removeAttrs prev.passthru [ "updateScript" ];
  })
