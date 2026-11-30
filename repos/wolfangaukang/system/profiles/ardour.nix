{ ... }:

# NOTE: See https://github.com/mcdonc/.nixconfig/videos/ardour/configuration.nix
{
  security.pam.loginLimits = [
    {
      domain = "@audio";
      item = "memlock";
      type = "-";
      value = "unlimited";
    }
  ];
}
