{
  boot = {
    loader.systemd-boot = {
      enable = true;
      # Cap boot entries so the ESP cannot fill up with old kernels and initrds.
      configurationLimit = 10;
    };
    # Allow systemd-boot to modify EFI variables (required for boot entry management)
    loader.efi.canTouchEfiVariables = true;
  };
}
