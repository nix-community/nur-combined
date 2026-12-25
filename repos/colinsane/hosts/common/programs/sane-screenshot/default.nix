{ ... }:
{
  sane.programs.sane-screenshot = {
    sandbox.whitelistSendNotifications = true;
    sandbox.whitelistWayland = true;
    sandbox.extraHomePaths = [
      "Pictures/Screenshots"
    ];
    sandbox.extraRuntimePaths = [
      "sway"
    ];
    sandbox.keepPidsAndProc = true; # it's required (to copy to the clipboard), but unsure why
    suggestedPrograms = [
      "grim"
      "jq"
      "kill"
      "libnotify"
      "printf"
      "slurp"
      "swappy"
      # "sway-contrib.grimshot"
      "wl-clipboard-rs"
    ];
  };
}
