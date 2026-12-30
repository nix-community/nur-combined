# Installs the image with lanzaboote or systemd-boot, signed if there is a key.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib) mkOption types;
  cfg = config.boot.alpineRecovery;
  # Its module may not be imported at all.
  lanzaboote = config.boot.lanzaboote or { enable = false; };
  systemdBoot = config.boot.loader.systemd-boot;
  esp = config.boot.loader.efi.efiSysMountPoint;

  install = pkgs.callPackage ../../pkgs/alpine-recovery/install.nix { };

  installArgs = {
    image = "${cfg.image}/alpine-recovery.efi";
    inherit esp;
  }
  // lib.optionalAttrs cfg.signing.enable {
    # Not interpolated, so that Nix does not copy the key to the store.
    key = toString cfg.signing.keyFile;
    # The certificate is public, and a path in a flake needs the copy.
    cert = lib.optionalString (cfg.signing.certFile != null) "${cfg.signing.certFile}";
  };
in
{
  options.boot = {
    alpineRecovery.signing = {
      enable = mkOption {
        type = types.bool;
        default = lanzaboote.enable;
        defaultText = lib.literalMD "whether lanzaboote is enabled";
        description = "Whether to sign the image for Secure Boot.";
      };
      keyFile = mkOption {
        type = types.nullOr types.externalPath;
        default = if lanzaboote.enable then toString lanzaboote.privateKeyFile else null;
        defaultText = lib.literalMD "lanzaboote's private key, if it is enabled";
        description = "Private key to sign with. It must not be in the Nix store.";
      };
      certFile = mkOption {
        type = types.nullOr types.path;
        default = if lanzaboote.enable then toString lanzaboote.publicKeyFile else null;
        defaultText = lib.literalMD "lanzaboote's certificate, if it is enabled";
        description = "Certificate of the private key.";
      };
    };

    # Wrapping the hook with a definition based on its own value would recurse
    # forever, so extend the option instead.
    loader.external.installHook = mkOption {
      apply =
        hook:
        if cfg.enable && lanzaboote.enable then
          install.mkHook (installArgs // { lzbtHook = hook; })
        else
          hook;
    };
  };

  config = lib.mkIf cfg.enable {
    boot.loader.systemd-boot.extraInstallCommands = lib.mkIf (
      systemdBoot.enable && !lanzaboote.enable
    ) (lib.mkAfter (install.mkInstallCommand installArgs));

    assertions = [
      {
        assertion = lanzaboote.enable || systemdBoot.enable;
        message = "boot.alpineRecovery needs boot.lanzaboote or boot.loader.systemd-boot.";
      }
      {
        assertion = cfg.signing.enable -> cfg.signing.keyFile != null && cfg.signing.certFile != null;
        message = "boot.alpineRecovery.signing needs both keyFile and certFile.";
      }
    ];
  };
}
