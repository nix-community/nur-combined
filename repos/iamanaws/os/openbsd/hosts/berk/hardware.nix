{ lib, ... }:
let
  duid = "b6c505db068f7ea1";
in
{
  boot.loader.stand-openbsd.console = lib.mkForce "pc0";
  fileSystems."/".device = lib.mkForce "${duid}.a";
  fileSystems."/boot/efi".device = lib.mkForce "${duid}.i";
}
