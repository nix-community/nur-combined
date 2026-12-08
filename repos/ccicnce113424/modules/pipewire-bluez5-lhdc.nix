{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.services.pipewire-bluez5-lhdc;

  # WirePlumber loads the bluez5 plugins, so this package's directory must come
  # first: the first `bluez5/libspa-bluez5.so` on SPA_PLUGIN_DIR resolves its
  # codec plugins (`bluez5/libspa-codec-bluez5-*.so`) through the same list.
  spaPluginDir = lib.concatStringsSep ":" [
    "${cfg.package}/lib/spa-0.2"
    "${config.services.pipewire.package}/lib/spa-0.2"
  ];
in
{
  options.services.pipewire-bluez5-lhdc = {
    enable = lib.mkEnableOption "LHDC v5 support in PipeWire's Bluetooth (bluez5) SPA plugins";

    package = lib.mkPackageOption pkgs "pipewire-bluez5-lhdc-git" { };
  };

  config = lib.mkIf cfg.enable {
    systemd.services.wireplumber.environment.SPA_PLUGIN_DIR =
      lib.mkIf config.services.pipewire.systemWide spaPluginDir;

    systemd.user.services.wireplumber.environment.SPA_PLUGIN_DIR = lib.mkIf (
      !config.services.pipewire.systemWide
    ) spaPluginDir;
  };

  meta.maintainers = with lib.maintainers; [ ccicnce113424 ];
}
