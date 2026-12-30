{
  callPackage,
  hyprlandPlugins,
}: {
  hypr-kinetic-scroll = callPackage ./hypr-kinetic-scroll {inherit (hyprlandPlugins) mkHyprlandPlugin;};
}
