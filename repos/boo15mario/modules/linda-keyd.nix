# linda-keyd as a service, turned on with services.linda-keyd.enable.
# Adapted from upstream Linda's nix/keyd-module.nix (getlinda/linda,
# the module its flake exports as nixosModules.linda-keyd), with the
# one change a consumer repo needs: the package option defaults to
# this repo's lnvda libraries build instead of being set by a flake
# wrapper. Everything comes from what the Meson build installs with
# keyd_service, as a distribution's package would have it: the unit,
# which also gives the helper /dev/uinput, and the polkit action.
# Only the user, which NixOS makes from its own options rather than
# from sysusers.d, and the module load of uinput, which NixOS takes
# from boot.kernelModules rather than from a package, are said here
# again.
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.services.linda-keyd;
in
{
  options.services.linda-keyd = {
    enable = lib.mkEnableOption "linda-keyd, which lets Linda take keys in the kernel, before any program has them, while Linda runs in the session in front";
    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.lnvda.libraries;
      defaultText = lib.literalExpression "pkgs.lnvda.libraries";
      description = "Linda's libraries package, built with the key capture service (keyd_service), whose unit and polkit action are installed.";
    };
    allowedGroup = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "linda";
      description = ''
        The group whose members alone may have their keys taken by linda-keyd. Any program of a
        member's session in front can still be admitted, as with the default, which lets in a
        program of any local user's session in front. Membership is read at each admission, so a
        user added to the group needs no new sign-in. The group is not made here.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    systemd.packages = [ cfg.package ];
    systemd.services.linda-keyd.wantedBy = [ "multi-user.target" ];
    # The polkit action, which polkit reads from the system profile's share/polkit-1.
    environment.systemPackages = [ cfg.package ];
    security.polkit.enable = true;
    # Only a refusal: a member is left to the action's own defaults, which allow the session in front
    # alone.
    security.polkit.extraConfig = lib.mkIf (cfg.allowedGroup != null) ''
      polkit.addRule(function(action, subject) {
        if (action.id == "io.github.mudb0y.linda.keyd.capture" && !subject.isInGroup(${builtins.toJSON cfg.allowedGroup})) {
          return polkit.Result.NO;
        }
      });
    '';
    boot.kernelModules = [ "uinput" ];
    users.users.linda-keyd = {
      isSystemUser = true;
      group = "linda-keyd";
      description = "Linda's key capture helper";
    };
    users.groups.linda-keyd = { };
  };
}
