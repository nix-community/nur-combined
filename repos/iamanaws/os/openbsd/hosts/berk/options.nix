{
  device = {
    system = "x86_64-openbsd";
    stateVersion = "25.05";
    users = [
      {
        name = "iamanaws";
        groups = [ "wheel" ];
        homeManager.enable = false;
      }
      {
        name = "fish";
        homeManager.enable = false;
      }
    ];
  };
}
