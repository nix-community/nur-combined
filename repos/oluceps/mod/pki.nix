{
  flake.modules.nixos.pki =
    { config, pkgs, ... }:
    {
      security = {
        pki = {
          certificateFiles = [
            "${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt"
            config.fn.pki.root_file
          ];
          caCertificateBlacklist = [
          ];
        };
      };

    };
}
