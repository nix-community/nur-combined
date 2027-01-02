{ inputs, ... }:
{
  imports = [ ./pre-commit.nix ];

  perSystem =
    {
      lib,
      pkgs,
      system,
      ...
    }:
    {
      checks = lib.optionalAttrs (system == "x86_64-linux") (
        import ../modules/abnt2ext/tests { inherit pkgs; }
        // import ../modules/adblock/tests { inherit pkgs; }
        // import ../modules/alpine-recovery/tests { inherit pkgs inputs; }
        // import ../modules/autossh-tunnels/tests { inherit pkgs; }
        // import ../modules/bind-mounts/tests { inherit pkgs; }
        // import ../modules/google-authenticator-singlesecret/tests { inherit pkgs; }
        // import ../modules/lanzaboote-memtest86/tests { inherit pkgs inputs; }
        // import ../modules/psfnova/tests { inherit pkgs; }
        // import ../modules/upnp/tests { inherit pkgs; }
        // import ../pkgs/alpine-recovery/tests { inherit pkgs; }
      );
    };
}
