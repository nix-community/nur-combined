{
  config,
  lib,
  pkgs,
  ...
}: let
  inherit
    (lib)
    makeSearchPath
    mkEnableOption
    mkIf
    ;

  cfg = config.my.music;
in {
  options.my.music.enable = mkEnableOption "music production setup (DAW, plugins, low-latency audio)";

  config = mkIf cfg.enable {
    environment.systemPackages = [
      pkgs.unstable.carla
      pkgs.unstable.reaper
      pkgs.unstable.neural-amp-modeler-lv2
      pkgs.unstable.guitarix
      pkgs.unstable.proteus
      pkgs.unstable.dragonfly-reverb
      pkgs.unstable.chow-centaur
      pkgs.unstable.lsp-plugins
      pkgs.unstable.crosspipe
      pkgs.unstable.tuxguitar
      pkgs.unstable.hydrogen
      pkgs.yabridge
      pkgs.yabridgectl
      pkgs.wineWow64Packages.stable
      # `pw-jack <app>` runs JACK apps against PipeWire's JACK libraries
      config.services.pipewire.package.jack
    ];

    environment.variables = let
      makePluginPath = format:
        (makeSearchPath format [
          "$HOME/.nix-profile/lib"
          "/run/current-system/sw/lib"
          "/etc/profiles/per-user/$USER/lib"
        ])
        + ":$HOME/.${format}";
    in {
      LV2_PATH = makePluginPath "lv2";
      VST3_PATH = makePluginPath "vst3";
      CLAP_PATH = makePluginPath "clap";
    };

    services.pipewire.extraConfig.pipewire."92-low-latency" = {
      "context.properties" = {
        "default.clock.rate" = 48000;
        "default.clock.quantum" = 128;
        "default.clock.min-quantum" = 32;
        "default.clock.max-quantum" = 512;
      };
    };
  };
}
