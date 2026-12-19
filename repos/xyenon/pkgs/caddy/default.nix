{
  callPackage,
  buildGoLatestModule,
  lib,
  sources,
}:

let
  caddy = callPackage ./package.nix { inherit buildGoLatestModule; };
  pluginSources = lib.filterAttrs (_n: v: (v.isCaddyPlugin or null) == "true") sources;
  plugins = lib.mapAttrsToList (
    _n: v: "${v.moduleName}@v0.0.0-${v.date}-${lib.substring 0 12 v.version}"
  ) pluginSources;
in
(caddy.withPlugins.override { }) {
  inherit plugins;
  hash = "sha256-6tQVwBVN6HuvxXG3Tb9slQF3wYA/hL2NPjVRwZH2S/s=";
}
