{ ... }:
{
  sane.programs.sane-wipe = {
    sandbox.method = "bunpen";
    sandbox.whitelistDbus.user.call."org.freedesktop.secrets" = "*"; # for `secret-tool` (TODO: reduce)
    sandbox.whitelistSystemctl = true;
    sandbox.keepPidsAndProc = true; # so that it can `kill` the programs being wiped
    sandbox.extraHomePaths = [
      # could be more specific, but at a maintenance cost.
      # TODO: needs updating, now that persisted data lives behind symlinks!
      #       both this list AND the script need patching for that.
      ".cache"
      ".config"
      ".local/share"
      ".librewolf"
      ".mozilla"
      ".persist/ephemeral/.cache"
      ".persist/ephemeral/.config"
      ".persist/ephemeral/.local/share"
      ".persist/ephemeral/.librewolf"
      ".persist/ephemeral/.mozilla"
      ".persist/plaintext/.cache"
      ".persist/plaintext/.config"
      ".persist/plaintext/.local/share"
      ".persist/plaintext/.librewolf"
      ".persist/plaintext/.mozilla"
      ".persist/private/.cache"
      ".persist/private/.config"
      ".persist/private/.local/share"
      ".persist/private/.librewolf"
      ".persist/private/.mozilla"
    ];
    suggestedPrograms = [ "pkill" ];
  };
}
