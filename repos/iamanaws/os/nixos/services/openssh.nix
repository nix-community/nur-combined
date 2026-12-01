{ modules, ... }:
{
  imports = [ modules.ssh.server ];

  services.openssh = {
    enable = true;
    ports = [ 3939 ];
    openFirewall = true;
    allowSFTP = false;
  };
}
