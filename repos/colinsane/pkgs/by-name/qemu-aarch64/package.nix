{
  lib,
  qemu,
  ...
}@args:
let
  args' = lib.removeAttrs args [
    "lib"
    "qemu"
  ];
in
# it's `pkgs.qemu` but with only `bin/qemu-aarch64` instead of all 30-ish binaries.
(qemu.override (
  {
    userOnly = true;
    hostCpuTargets = [ "aarch64-linux-user" ];
  }
  // args'
)).overrideAttrs
  (prevAttrs: {
    pname = "qemu-aarch64";
    meta = (prevAttrs.meta or { }) // {
      mainProgram = "qemu-aarch64";
      description = "QEMU user space emulator for aarch64 Linux binaries";
    };
  })
