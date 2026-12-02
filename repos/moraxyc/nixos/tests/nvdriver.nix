{
  lib,
  pkgs,
}:

pkgs.testers.runNixOSTest {
  name = "nvdriver";

  nodes.machine = _: {
    imports = [ ../modules/hardware/nvdriver.nix ];

    hardware.nvdriver = {
      enable = true;
      # Accepts the NVIDIA license for this test only.
      package = pkgs.nvdriver.overrideAttrs (old: {
        passthru = old.passthru // {
          driver = old.passthru.driver.override { acceptLicense = true; };
          firmware = old.passthru.firmware.override { acceptLicense = true; };
        };
      });
      settings.runtime_engines = false;
    };
  };

  testScript = ''
    machine.wait_for_unit("multi-user.target")

    lsmod = machine.succeed("lsmod")
    assert "nvidia_rs " in lsmod, lsmod
    assert "nvidia_rs_uvm_bridge" in lsmod, lsmod
    assert "nvidia_rs_modeset_bridge" in lsmod, lsmod

    machine.succeed("test -c /dev/nvidia-rsctl")
    assert machine.succeed("cat /sys/module/nvidia_rs/parameters/pci_target").strip() == "*"
    assert machine.succeed("cat /sys/module/nvidia_rs/parameters/runtime_engines").strip() == "N"
    assert "nouveau" in machine.succeed("cat /etc/modprobe.d/nixos.conf")

    machine.succeed("test -L /dev/nvidiactl")
    machine.succeed("test -L /dev/nvidia-uvm")

    machine.succeed("ls /run/current-system/firmware/nvidia/580.178.04/gsp_ga10x.bin*")
    machine.succeed("ls /run/current-system/firmware/nvidia/620.70.06/gsp_ga10x.bin*")
    machine.succeed("ls /run/current-system/firmware/nvidia-rs/580.178.04/gv100.fw*")

    machine.succeed("test -e /run/opengl-driver/lib/libcuda.so.1")
    machine.succeed("command -v nvidia-smi")
  '';

  meta.maintainers = with lib.maintainers; [ moraxyc ];
}
