# Installs the image with lanzaboote, signed with its keys, or with plain
# systemd-boot, unsigned.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.boot.alpineRecovery;
  # Its module may not be imported at all.
  lanzaboote = config.boot.lanzaboote or { enable = false; };
  systemdBoot = config.boot.loader.systemd-boot;

  installer = pkgs.callPackage ./install.nix { };
  installArgs = [
    "${cfg.image}/alpine-recovery.efi"
    config.boot.loader.efi.efiSysMountPoint
  ]
  ++ lib.optionals lanzaboote.enable [
    # Not interpolated, so that Nix does not copy the key to the store.
    (toString lanzaboote.privateKeyFile)
    "${lanzaboote.publicKeyFile}"
  ];

  # A problem with the image must not fail the rebuild.
  installCommand = ''
    if ! ${lib.getExe installer} ${lib.escapeShellArgs installArgs}; then
      echo $'\nWARNING: recovery image was not updated. See the error above.' >&2
      echo $'WARNING: NixOS itself was installed normally.\n' >&2
    fi
  '';

  mkHook =
    lanzabooteHook:
    pkgs.writeShellScript "install-boot-loader-and-recovery" ''
      ${lanzabooteHook} "$@" || exit $?
      ${installCommand}
    '';
in
{
  # Wrapping the hook with a definition based on its own value would recurse
  # forever, so extend the option instead.
  options.boot.loader.external.installHook = lib.mkOption {
    apply = hook: if cfg.enable && lanzaboote.enable then mkHook hook else hook;
  };

  config = lib.mkIf cfg.enable {
    boot.loader.systemd-boot.extraInstallCommands = lib.mkIf (
      systemdBoot.enable && !lanzaboote.enable
    ) (lib.mkAfter installCommand);
  };
}
