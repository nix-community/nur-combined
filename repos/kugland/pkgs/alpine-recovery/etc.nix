# The files in /etc that have values from Nix.
{
  lib,
  linkFarm,
  runCommand,
  symlinkJoin,
  writeText,
  kbd,
  libarchive,
  apks,
  keymap,
  xkbLayout,
  font,
  consolePackages,
  disks,
  consoles,
  hostName,
  mirror,
  extraInitCommands,
}:
let
  consoleEnv = symlinkJoin {
    name = "alpine-recovery-console-env";
    paths = consolePackages ++ [ kbd ];
  };

  fontFile = runCommand "font.psf" {
    inherit font;
    fonts = "${consoleEnv}/share/consolefonts";
  } "source ${./find-font.sh}";

  keymapFile = runCommand "keymap.bmap" {
    nativeBuildInputs = [ libarchive ];
    inherit keymap;
    repository = "${apks}";
  } "source ${./find-keymap.sh}";

  mountOptions =
    mount: if mount.options == [ ] then "defaults" else lib.concatStringsSep "," mount.options;

  consoleLines = map (tty: "${tty}::respawn:-/bin/bash") consoles;

  texts = {
    hostname = ''
      ${hostName}
    '';

    inittab = ''
      ${lib.concatStringsSep "\n" consoleLines}
      ::ctrlaltdel:/sbin/reboot
      ::shutdown:/bin/umount -a -r
    '';

    # systemd-boot sorts UKIs by ID. "zz" puts this one after NixOS.
    os-release = ''
      ID=zz-alpine-recovery
      NAME="Alpine Recovery"
      PRETTY_NAME="Alpine Recovery ${apks.version}"
      VERSION_ID=${apks.version}
    '';

    "apk/repositories" = ''
      ${mirror}/v${apks.branch}/main
      ${mirror}/v${apks.branch}/community
    '';

    "X11/xorg.conf.d/00-keyboard.conf" = ''
      Section "InputClass"
        Identifier "keyboard"
        MatchIsKeyboard "on"
        Option "XkbLayout" "${xkbLayout}"
      EndSection
    '';

    "recovery-disks.sh" = lib.toShellVars {
      inherit (disks) luks swap;
      mount_points = lib.catAttrs "mountPoint" disks.mounts;
      mount_devices = lib.catAttrs "device" disks.mounts;
      mount_types = lib.catAttrs "fsType" disks.mounts;
      mount_options = map mountOptions disks.mounts;
    };
  }
  // lib.optionalAttrs (extraInitCommands != "") { init-extra = extraInitCommands; };

  textFiles = lib.mapAttrs (name: writeText (baseNameOf name)) texts;
in
linkFarm "alpine-recovery-etc" (
  textFiles
  // {
    "keymap.bmap" = keymapFile;
  }
  // lib.optionalAttrs (font != null) { "font.psf" = fontFile; }
)
