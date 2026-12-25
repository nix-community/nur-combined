{ ... }:
{
  sane.programs.vulkan-tools = {
    # `vulkaninfo`, `vkcube`
    sandbox.whitelistDri = true;
    sandbox.whitelistWayland = true;
    sandbox.whitelistX = true;
    sandbox.extraPaths = [
      "/sys/dev/char"
      "/sys/devices"
    ];
  };
}
