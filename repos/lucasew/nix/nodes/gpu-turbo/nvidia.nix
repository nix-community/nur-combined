{ config, ... }:
{
  hardware.nvidia = {
    package = config.boot.kernelPackages.nvidia_x11_legacy470;
    # Headless cloud GPU: nvidia-settings (legacy 470) still pulls broken gtk2.
    nvidiaSettings = false;
  };

  hardware.graphics.enable = true;

  services.xserver.videoDrivers = [ "nvidia" ];
}
