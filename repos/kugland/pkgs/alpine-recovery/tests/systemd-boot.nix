# A NixOS machine with plain systemd-boot installs the image and boots it.
{
  pkgs,
  image,
}:
{
  alpine-recovery-systemd-boot = pkgs.testers.runNixOSTest {
    name = "alpine-recovery-systemd-boot";

    nodes.machine = {
      imports = [ ../../../modules/alpine-recovery ];
      virtualisation = {
        useBootLoader = true;
        useEFIBoot = true;
        memorySize = 2048;
      };
      boot = {
        loader = {
          systemd-boot.enable = true;
          efi.canTouchEfiVariables = true;
        };
        alpineRecovery = {
          enable = true;
          package = image.override { compressionLevel = 1; };
          consoles = [ "ttyS0" ];
          kernelParams = [
            "console=ttyS0"
            "fbcon=nodefer"
          ];
        };
      };
      # To run the boot loader installation again.
      system.switch.enable = true;
      nix.enable = true;
      # systemd-boot needs it to stay the same after a reboot.
      environment.etc."machine-id".text = "1234567890abcdef1234567890abcdef\n";
    };

    testScript = ''
      image = "/boot/EFI/Linux/alpine-recovery.efi"
      machine.wait_for_unit("multi-user.target")
      machine.succeed(f"test -s {image}")
      before = machine.succeed(f"sha256sum {image}")

      # systemd-boot's own cleanup must leave the image alone.
      machine.succeed("NIXOS_INSTALL_BOOTLOADER=1 /run/current-system/bin/switch-to-configuration boot")
      assert machine.succeed(f"sha256sum {image}") == before
      assert "alpine-recovery.efi" in machine.succeed("bootctl list")

      machine.succeed("bootctl set-oneshot alpine-recovery.efi")
      machine.shutdown()
      machine.start()
      machine.wait_for_console_text("Welcome to Alpine Recovery")
      machine.crash()
    '';
  };
}
