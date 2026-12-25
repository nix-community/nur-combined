{ ... }:
{
  sane.programs.gnome-disk-utility = {
    # gnome-disks
    # XXX(2024-09-02): fails to show any disks even when run as `BUNPEN_DISABLE=1 sudo -E gnome-disks`.
    buildCost = 1;
    sandbox.whitelistDbus.system = true;
    sandbox.whitelistWayland = true;
    sandbox.extraHomePaths = [
      "tmp"
      "use/iso"
      # TODO: probably need /dev and such
    ];
  };
}
