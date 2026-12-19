{ self, ... }:
{
  flake.modules.nixos.realm-server =
    {
      pkgs,
      config,
      ...
    }:
    {
      realm.spire.server.upstream = {
        enable = true;
        certificate = self.fn.${pkgs.stdenv.hostPlatform.system}.pki.realm-spire_file;
        bundle = self.fn.${pkgs.stdenv.hostPlatform.system}.pki.realm-spire_file;
        keyFile = config.vaultix.secrets.realm-spire-upstream-key.path;
      };
      services.spire.server.settings.server = {
        ca_key_type = "ml-dsa-87";
        # Current SPIFFE consumers need an ECDSA key in the JWT bundle.
        jwt_key_type = "ec-p256";
      };
      systemd.services.spire-server = {
        requires = [ "vaultix-activate.service" ];
        after = [ "vaultix-activate.service" ];
        restartTriggers = [ config.vaultix.secrets.realm-spire-upstream-key.file ];
      };
      vaultix.secrets.realm-spire-upstream-key = {
        owner = "root";
        group = "root";
        mode = "0400";
      };
    };
}
