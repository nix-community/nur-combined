# The image that the checks boot, and the function that makes a check of it in QEMU.
{ pkgs }:
let
  inherit (pkgs) lib;
  firmware = pkgs.OVMFFull.fd;
  driver = pkgs.linkFarm "alpine-recovery-test-driver" { "vm.py" = ./vm.py; };
in
rec {
  image = pkgs.callPackage ../. { };

  testImage = image.override {
    consoles = [
      "tty1"
      "ttyS0"
    ];
    kernelParams = [
      "console=ttyS0"
      "fbcon=nodefer"
    ];
    compressionLevel = 1;
  };

  # Runs script, which finds the other attributes in its environment.
  vmCheck =
    script:
    {
      image ? testImage,
      tools ? [ ],
      ...
    }@args:
    let
      name = lib.removeSuffix ".py" (baseNameOf script);
      env = removeAttrs args [
        "image"
        "tools"
      ];
    in
    pkgs.runCommand "alpine-recovery-${name}-check"
      (
        {
          nativeBuildInputs = [
            (pkgs.python3.withPackages (p: [ p.pexpect ]))
            pkgs.dosfstools
            pkgs.mtools
            pkgs.qemu_kvm
          ]
          ++ tools;
          requiredSystemFeatures = [ "kvm" ];
          PYTHONPATH = driver;
          PYTHONDONTWRITEBYTECODE = "1";
          IMAGE = "${image}/alpine-recovery.efi";
          OVMF_CODE = firmware.firmware;
          OVMF_VARS = firmware.variables;
        }
        // env
      )
      ''
        python3 ${script}
        touch $out
      '';
}
