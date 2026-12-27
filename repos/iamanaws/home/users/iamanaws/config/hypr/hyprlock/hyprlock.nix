{ hostConfig, lib, ... }:
let
  # Load base configuration dynamically
  minimal = import ./config/minimal.nix;
  xscreensaver = import ./config/xscreensaver.nix;
in
{
  programs.hyprlock = {
    enable = true;

    settings = lib.recursiveUpdate minimal {

      # source = "$HOME/.config/hypr/mocha.conf";

      general = {
        # Solid background, no capture needed
        disable_screencopy = true;
        hide_cursor = true;
      };

      auth.fingerprint = {
        enabled = hostConfig.device.hostname == "archimedes";
        ready_message = "$ready_message";
        present_message = "$present_message";
      };
    };
  };
}
