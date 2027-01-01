{ ... }:
{
  # SSH config now managed by modot
  # See: config/.ssh/config.tmpl and authorized_keys

  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = true;
    };
  };

  programs.mosh.enable = true;
}
