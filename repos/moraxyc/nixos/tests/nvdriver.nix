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
      package = pkgs.nvdriver;
      settings = {
        pci_target = "*";
        runtime_engines = true;
      };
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
    assert machine.succeed("cat /sys/module/nvidia_rs/parameters/runtime_engines").strip() == "Y"
    assert "nouveau" in machine.succeed("cat /etc/modprobe.d/nixos.conf")
  '';

  meta.maintainers = with lib.maintainers; [ moraxyc ];
}
