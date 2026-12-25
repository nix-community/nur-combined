{ ... }:
{
  sane.programs.libnotify = {
    sandbox.whitelistDbus.user = true; # TODO: reduce  # notify-send
  };
}
