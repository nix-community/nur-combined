{ nixosConfig, ... }:
{
  xdg.enable = true;
  home.preferXdgDirectories = true;
  home.stateVersion = nixosConfig.system.stateVersion;
}
