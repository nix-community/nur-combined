{ ... }:
{
  sane.programs.sane-color-picker = {
    sandbox.whitelistDbus.user = true; # TODO: reduce  # required for eyedropper to work
    sandbox.whitelistWayland = true;
    sandbox.keepPidsAndProc = true; # required by wl-clipboard
    suggestedPrograms = [
      "gnugrep"
      "printf"
      "wl-clipboard-rs"
      # "zenity"
    ];
    sandbox.mesaCacheDir = ".cache/sane-color-picker/mesa"; # TODO: is this the correct app-id?
  };
}
