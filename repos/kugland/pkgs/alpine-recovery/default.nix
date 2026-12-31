# A recovery system in a single unsigned UKI. The initramfs is the whole
# system, so it runs from RAM.
{
  lib,
  buildEnv,
  callPackage,
  pkgsStatic,
  runCommand,
  binutils-unwrapped,
  writeText,
  cpio,
  kbd,
  systemd,
  systemdUkify,
  zstd,
  # A name or path that loadkeys accepts.
  keymap ? "us",
  # The layout in X, for gparted-up: layout, model, variant and options, as in
  # services.xserver.xkb. Without a layout, it follows the keymap.
  # extraLayouts has layouts that Alpine does not have, of which only symbolsFile
  # is used.
  xkb ? { },
  # A font name or the path of a PSF file, or null to keep the kernel's font.
  font ? null,
  # Where to look for the keymap and font by name, besides kbd.
  consolePackages ? [ ],
  # The disks for nixos-unlock, nixos-mount and discard-hibernation, in crypttab
  # and fstab format. The NixOS module sets these.
  crypttab ? "",
  fstab ? "",
  # Early-initrd images with CPU microcode, such as intel-ucode.img.
  microcode ? [ ],
  consoles ? [
    "tty1"
    "tty2"
    "tty3"
  ],
  # Names of more packages from the Extended ISO. Install scripts do not run.
  extraPackages ? [ ],
  # Names of more modules from Alpine's linux-lts. They are loaded on demand.
  extraKernelModules ? [ ],
  # Patterns of more firmware files, relative to lib/firmware in linux-firmware.
  extraFirmware ? [ ],
  linux-firmware,
  # Without nodefer, the framebuffer console only starts at the first output,
  # and init would set the font too early.
  kernelParams ? [
    "quiet"
    "fbcon=nodefer"
  ],
  # Name and position in the boot menu. systemd-boot sorts UKIs by the ID in
  # their os-release; "zz" puts this one after NixOS.
  title ? "Alpine Recovery",
  sortKey ? "zz-alpine-recovery",
  hostName ? "recovery",
  # Where apk downloads packages from in the running system.
  mirror ? "https://dl-cdn.alpinelinux.org/alpine",
  # Paths of more static programs. Only the programs themselves are copied, to
  # /opt/static/bin. Alpine's programs of the same name come first in PATH.
  extraTools ? [ ],
  # wifi-up, with the drivers for common cards. Most cards also need their
  # firmware in extraFirmware.
  wifi ? true,
  # Shown when a shell starts on a console.
  helpText ? import ./help.nix { inherit lib wifi; },
  # Shell commands to run just before the consoles start.
  extraInitCommands ? "",
  # For zstd. The checks lower it to build variants of the image quickly.
  compressionLevel ? 19,
}:
let
  iso = callPackage ./iso.nix { };
  apks = callPackage ./apks.nix { inherit iso; };
  rootfs = callPackage ./rootfs.nix {
    inherit
      apks
      extraPackages
      extraKernelModules
      extraFirmware
      linux-firmware
      mirror
      wifi
      ;
  };

  inittab = writeText "inittab" ''
    ${lib.concatMapStringsSep "\n" (tty: "${tty}::respawn:-/bin/bash") consoles}
    ::ctrlaltdel:/sbin/reboot
    ::shutdown:/bin/umount -a -r
  '';

  osRelease =
    let
      quote = text: "\"${lib.escape [ "\\" "\"" "$" "`" ] text}\"";
    in
    writeText "os-release" ''
      ID=${sortKey}
      NAME=${quote title}
      PRETTY_NAME=${quote "${title} ${iso.version}"}
      VERSION_ID=${iso.version}
    '';

  # In the format of systemd's table, where "-" is an empty field.
  xkbModelMap =
    if xkb.layout or null == null then
      "${systemd}/share/systemd/kbd-model-map"
    else
      let
        field =
          name:
          let
            value = lib.replaceStrings [ " " "\t" "\n" ] [ "" "" "" ] (xkb.${name} or "");
          in
          if value == "" then "-" else value;
      in
      writeText "kbd-model-map" ''
        ${keymap} ${
          lib.concatMapStringsSep " " field [
            "layout"
            "model"
            "variant"
            "options"
          ]
        }
      '';

  consoleEnv = buildEnv {
    name = "alpine-recovery-console-env";
    paths = [ kbd ] ++ consolePackages;
    pathsToLink = [
      "/share/consolefonts"
      "/share/keymaps"
    ];
  };

  # Not on the ISO. Only the programs are copied, since static ones need no
  # other store paths.
  tools = [
    "${pkgsStatic.ddrescue}/bin/ddrescue"
    "${pkgsStatic.gpm}/bin/gpm"
    "${pkgsStatic.ntfs3g}/bin/ntfs-3g"
    "${pkgsStatic.ntfs3g}/bin/ntfsfix"
    "${pkgsStatic.smartmontools}/bin/smartctl"
  ]
  ++ extraTools;

  stub = callPackage ./stub.nix { };

  initExtra = writeText "init-extra" extraInitCommands;

  initrd =
    runCommand "alpine-recovery-initrd-${iso.version}"
      {
        nativeBuildInputs = [
          binutils-unwrapped
          cpio
          kbd
          zstd
        ];
      }
      ''
        export LOADKEYS_KEYMAP_PATH="${consoleEnv}/share/keymaps/**"
        loadkeys -b -u ${lib.escapeShellArg "${keymap}"} > keymap.bmap
        # The layout in X, for gparted-up. Without an explicit one, stays empty if
        # systemd does not know the keymap, or if it is a file.
        awk -v keymap=${lib.escapeShellArg "${keymap}"} '
          function option(name, value) {
            if (value != "" && value != "-") printf "  Option \"%s\" \"%s\"\n", name, value
          }
          $1 == keymap {
            print "Section \"InputClass\""
            print "  Identifier \"keyboard\""
            print "  MatchIsKeyboard \"on\""
            option("XkbLayout", $2)
            option("XkbModel", $3)
            option("XkbVariant", $4)
            option("XkbOptions", $5)
            print "EndSection"
            exit
          }
        ' ${xkbModelMap} > keyboard.conf

        font=${lib.escapeShellArg (lib.optionalString (font != null) "${font}")}
        if [ -n "$font" ]; then
          case $font in
            /*) candidates=("$font") ;;
            *) candidates=(${consoleEnv}/share/consolefonts/"$font"{,.psfu,.psf}{,.gz}) ;;
          esac
          for file in "''${candidates[@]}"; do
            [ -f "$file" ] || continue
            case $file in
              *.gz) zcat "$file" ;;
              *) cat "$file" ;;
            esac > font.psf
            break
          done
          if ! [ -s font.psf ]; then
            echo "alpine-recovery: font not found: $font" >&2
            exit 1
          fi
        fi

        declare -A names
        for tool in ${lib.escapeShellArgs tools}; do
          if ! [ -f "$tool" ] || ! readelf -hW "$tool" >/dev/null 2>&1 ||
            readelf -lW "$tool" | grep -q INTERP || readelf -dW "$tool" | grep -q NEEDED; then
            echo "alpine-recovery: not a static program: $tool" >&2
            exit 1
          fi
          # Without the hash, if the program is a store path itself.
          name=$(stripHash "$tool")
          if [ -n "''${names[$name]:-}" ]; then
            echo "alpine-recovery: duplicate program: $name" >&2
            exit 1
          fi
          names[$name]=$tool
        done

        cp -r ${rootfs}/root root
        chmod -R u+w root
        cd root
        mkdir -p dev proc sys run mnt root tmp usr/bin opt/static/bin etc/profile.d
        chmod 700 root
        chmod 1777 tmp
        rm -f etc/fstab
        # gpm exits if it cannot write its PID file here.
        ln -s /run var/run

        install -m 755 ${./files/init} init
        install -m 644 ${inittab} etc/inittab
        echo ${lib.escapeShellArg hostName} > etc/hostname
        if [ -s ${initExtra} ]; then
          install -m 644 ${initExtra} etc/init-extra
        fi
        install -m 755 ${./files/net-up} usr/bin/net-up
        ${lib.optionalString wifi "install -m 755 ${./files/wifi-up} usr/bin/wifi-up"}
        install -m 755 ${./files/gparted-up} usr/bin/gparted-up
        install -m 755 ${./files/nixos-chroot} usr/bin/nixos-chroot
        install -m 755 ${./files/disk-links} usr/bin/disk-links
        install -m 755 ${./files/nixos-unlock} usr/bin/nixos-unlock
        install -m 755 ${./files/nixos-mount} usr/bin/nixos-mount
        install -m 755 ${./files/discard-hibernation} usr/bin/discard-hibernation
        install -D -m 644 ${./files/nixos-disks.sh} usr/lib/nixos-disks.sh
        # The scripts skip a last line without a newline.
        install -m 644 ${writeText "nixos-crypttab" "${crypttab}\n"} etc/nixos-crypttab
        install -m 644 ${writeText "nixos-fstab" "${fstab}\n"} etc/nixos-fstab
        # Apart from Alpine's own directories, so that installing a package with the
        # same program does not overwrite it. It is last in PATH.
        for name in "''${!names[@]}"; do
          install -m 755 "''${names[$name]}" "opt/static/bin/$name"
        done
        # mount only looks for helpers in /sbin.
        ln -s /opt/static/bin/ntfs-3g sbin/mount.ntfs-3g
        install -m 644 ${./files/mdev.conf} etc/mdev.conf
        install -m 644 ${./files/modules-load} etc/modules-load
        install -m 644 ${./files/profile} etc/profile.d/recovery.sh
        # The newline separates the text from the prompt.
        install -m 644 ${writeText "recovery-help" "${helpText}\n"} etc/recovery-help
        install -m 644 ${./files/bashrc} etc/bash/recovery.sh
        sed -i '/^root:/s|/bin/sh$|/bin/bash|' etc/passwd
        install -m 644 ../keymap.bmap etc/keymap.bmap
        if [ -s ../keyboard.conf ]; then
          install -D -m 644 ../keyboard.conf etc/X11/xorg.conf.d/00-keyboard.conf
        fi
        # gparted-up installs Alpine's own layouts around these.
        ${lib.concatStrings (
          lib.mapAttrsToList (name: layout: ''
            install -D -m 644 ${layout.symbolsFile} usr/share/X11/xkb/symbols/${lib.escapeShellArg name}
          '') (lib.filterAttrs (_: layout: layout.symbolsFile or null != null) (xkb.extraLayouts or { }))
        )}
        if [ -e ../font.psf ]; then
          install -m 644 ../font.psf etc/font.psf
        fi

        find . -exec touch -h -d "@$SOURCE_DATE_EPOCH" {} +
        find . -print0 | LC_ALL=C sort -z |
          cpio --null -o -H newc -R 0:0 --reproducible |
          zstd -${toString compressionLevel} -T$NIX_BUILD_CORES > $out
      '';
in
runCommand "alpine-recovery-${iso.version}"
  {
    nativeBuildInputs = [ systemdUkify ];
    passthru = {
      inherit
        compressionLevel
        apks
        initrd
        iso
        microcode
        rootfs
        stub
        ;
      # Only for ci.nix, which would otherwise push the image and the 1.5 GB ISO
      # to the binary cache.
      preferLocalBuild = true;
    };
    meta = {
      description = "Alpine recovery system in a unified kernel image";
      platforms = [ "x86_64-linux" ];
    };
  }
  ''
    mkdir $out
    ${lib.optionalString (microcode != [ ]) "cat ${lib.escapeShellArgs microcode} > microcode.img"}
    ukify build \
      --stub ${stub}/linuxx64.efi.stub \
      --linux ${rootfs}/vmlinuz \
      ${lib.optionalString (microcode != [ ]) "--microcode microcode.img"} \
      --initrd ${initrd} \
      --cmdline ${lib.escapeShellArg (lib.concatStringsSep " " kernelParams)} \
      --os-release @${osRelease} \
      --uname "$(basename ${rootfs}/root/lib/modules/*)" \
      --output $out/alpine-recovery.efi
  ''
