{
  hostConfig,
  lib,
  pkgs,
  ...
}:
let
  brightnessctl = lib.getExe pkgs.brightnessctl;
  dpms = action: "hyprctl dispatch 'hl.dsp.dpms({action = \"${action}\"})'";
in
{
  services.hypridle = {
    enable = true;

    settings = {
      general = {
        lock_cmd = "pidof hyprlock || hyprlock"; # avoid starting multiple hyprlock instances.
        on_unlock_cmd = dpms "on"; # screen on when unlocking (fprintd)
        before_sleep_cmd = "loginctl lock-session"; # lock before suspend.
        after_sleep_cmd = dpms "on"; # to avoid having to press a key twice to turn on the display.
      };

      listener =
        lib.optionals (hostConfig.device.hostname == "archimedes") [
          {
            timeout = 150; # 2.5min.
            on-timeout = "${brightnessctl} -s set 10"; # set monitor backlight to minimum, avoid 0 on OLED monitor.
            on-resume = "${brightnessctl} -r"; # monitor backlight restore.
          }
          {
            # turn off keyboard backlight, comment out this section if you dont have a keyboard backlight.
            timeout = 150; # 2.5min.
            on-timeout = "${brightnessctl} -sd tpacpi::kbd_backlight set 0"; # turn off keyboard backlight.
            on-resume = "${brightnessctl} -rd tpacpi::kbd_backlight"; # turn on keyboard backlight.
          }
        ]
        ++ [
          # {
          #   # test if command found
          #   timeout = 10;
          #   on-timeout = "";
          # }
          {
            timeout = 300; # 5min
            on-timeout = "loginctl lock-session"; # lock screen when timeout has passed
          }
          {
            timeout = 330; # 5.5min
            on-timeout = dpms "off"; # screen off when timeout has passed
            on-resume = dpms "on"; # screen on when activity is detected after timeout has fired.
          }
          {
            timeout = 900; # 15min
            on-timeout = "systemctl suspend"; # suspend pc
          }
        ];
    };
  };
}
