# A recovery system in a single unsigned UKI. The initramfs is the whole
# system, so it runs from RAM.
{
  lib,
  callPackage,
  runCommand,
  systemdUkify,
  writeText,
  # A name from Alpine's kbd-bkeymaps, for the consoles.
  keymap ? "us",
  # A layout that Alpine has, for X in gparted-up.
  xkbLayout ? "us",
  # A font name or the path of a PSF file, or null to keep the kernel's font.
  font ? null,
  # Where to look for the font by name, besides kbd.
  consolePackages ? [ ],
  # The disks for nixos-unlock, nixos-mount and discard-hibernation. The NixOS
  # module sets these. Each mount has a mountPoint, device, fsType and options.
  disks ? {
    luks = { };
    mounts = [ ];
    swap = [ ];
  },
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
  hostName ? "recovery",
  # Where apk downloads packages from in the running system.
  mirror ? "https://dl-cdn.alpinelinux.org/alpine",
  # Shell commands to run just before the consoles start.
  extraInitCommands ? "",
  # For zstd. The checks lower it to build variants of the image quickly.
  compressionLevel ? 19,
}:
let
  apks = callPackage ./apks.nix { };
  rootfs = callPackage ./rootfs.nix {
    inherit
      apks
      extraPackages
      extraKernelModules
      extraFirmware
      linux-firmware
      ;
  };
  etc = callPackage ./etc.nix {
    inherit
      apks
      keymap
      xkbLayout
      font
      consolePackages
      disks
      consoles
      hostName
      mirror
      extraInitCommands
      ;
  };
  initrd = callPackage ./initrd.nix {
    inherit
      apks
      rootfs
      etc
      compressionLevel
      ;
  };
  stub = callPackage ./stub.nix { };

  # ukify takes only one file.
  microcodeFile = runCommand "microcode.img" { } "cat ${lib.escapeShellArgs microcode} > $out";

  ukiConf = writeText "uki.conf" (
    lib.generators.toINI { } {
      UKI = {
        Stub = "${stub}/linuxx64.efi.stub";
        Linux = "${rootfs}/vmlinuz";
        Initrd = "${initrd}";
        Cmdline = lib.concatStringsSep " " kernelParams;
        OSRelease = "@${etc}/os-release";
      }
      // lib.optionalAttrs (microcode != [ ]) { Microcode = "${microcodeFile}"; };
    }
  );
in
runCommand "alpine-recovery-${apks.version}"
  {
    nativeBuildInputs = [ systemdUkify ];
    passthru = {
      inherit
        apks
        compressionLevel
        disks
        etc
        keymap
        microcode
        rootfs
        xkbLayout
        ;
      inherit (import ./contents.nix) fsTypes;
      # Only for ci.nix, which would otherwise push the image to the binary
      # cache.
      preferLocalBuild = true;
    };
    meta = {
      description = "Alpine recovery system in a unified kernel image";
      platforms = [ "x86_64-linux" ];
    };
  }
  ''
    mkdir $out
    ukify build --config=${ukiConf} --output=$out/alpine-recovery.efi
  ''
