# Checks for the NixOS module and the installer, exposed as flake checks.
{
  pkgs,
  inputs,
}:
let
  inherit (pkgs) lib;
  inherit (import ../../../pkgs/alpine-recovery/tests/vm.nix { inherit pkgs; }) image vmCheck;
  installer = lib.getExe (pkgs.callPackage ../install.nix { });
  efi = "${pkgs.systemd}/lib/systemd/boot/efi";

  # Small stand-ins for the image. The installer does not care what it signs.
  imageA = "${efi}/systemd-bootx64.efi";
  imageB = "${efi}/linuxx64.efi.stub";
  fakePackage =
    pkgs.runCommand "fake-alpine-recovery" { } "install -D ${imageA} $out/alpine-recovery.efi"
    // {
      override = _: fakePackage;
    };

  bootLoaderOf =
    esp: extra:
    (pkgs.nixos [
      ../.
      {
        boot.alpineRecovery = {
          enable = true;
          package = fakePackage;
        };
        boot.loader.efi.efiSysMountPoint = esp;
      }
      extra
    ]).config.boot.loader;

  # Lanzaboote's hook is replaced by one that only notes its arguments.
  hook =
    {
      key ? "one.key",
      status ? 0,
    }:
    (bootLoaderOf "hook-esp" {
      options.boot.lanzaboote = lib.mkOption { };
      config.boot = {
        lanzaboote = {
          enable = true;
          privateKeyFile = key;
          publicKeyFile = "one.pem";
        };
        loader.external = {
          enable = true;
          installHook = pkgs.writeShellScript "lzbt" ''
            echo "$@" > lzbt-args
            exit ${toString status}
          '';
        };
      };
    }).external.installHook;

  # Nothing can be installed there.
  failingCommand =
    (bootLoaderOf "/dev/null" { boot.loader.systemd-boot.enable = true; })
    .systemd-boot.extraInstallCommands;
in
{
  alpine-recovery-module = import ./module.nix { inherit pkgs inputs; };
  alpine-recovery-systemd-boot = import ./systemd-boot.nix { inherit pkgs image; };

  alpine-recovery-secureboot = vmCheck ./secureboot.py {
    tools = with pkgs; [
      cpio
      openssl
      python3Packages.virt-firmware
      sbsigntool
    ];
    INSTALLER = installer;
    SYSTEMD_BOOT = "${efi}/systemd-bootx64.efi";
  };

  alpine-recovery-install = pkgs.runCommand "alpine-recovery-install-check" {
    nativeBuildInputs = with pkgs; [
      openssl
      sbsigntool
    ];
    INSTALLER = installer;
    IMAGE_A = imageA;
    IMAGE_B = imageB;
    HOOK_OK = hook { };
    HOOK_BAD_KEY = hook { key = "missing.key"; };
    HOOK_LZBT_FAILS = hook { status = 3; };
    # systemd-boot runs the command in a script like this one.
    COMMAND_FAILS = pkgs.writeShellScript "strict" ''
      set -euo pipefail
      ${failingCommand}
      echo "still running"
    '';
  } "source ${./install.sh}";
}
