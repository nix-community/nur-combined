{ ... }:
{
  sane.programs.gparted = {
    # gparted: run with `sudo -E gparted` (-E to keep the wayland socket)
    sandbox.tryKeepUsers = true;
    sandbox.capabilities = [
      "dac_override"
      "sys_admin"
    ];
    sandbox.extraPaths = [
      "/dev" # necessary to see any devices
      "/proc" # silences segfaults when it invokes `pidof` on its children
      "/sys" # silences "partition has been written but unable to inform the kernel ..."
    ];
    sandbox.extraRuntimePaths = [
      "dconf" # silences "unable to create file '/run/user/colin/dconf/user': Permission denied.  dconf will not work properly."
    ];
    sandbox.whitelistWayland = true;
  };
}
