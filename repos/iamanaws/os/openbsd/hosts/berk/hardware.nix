{ lib, ... }:
{
  boot.loader.stand-openbsd.console = lib.mkForce "pc0";
  fileSystems."/".device = lib.mkForce "5c17ba1249abad7c.a";
  fileSystems."/boot/efi".device = lib.mkForce "b2f8643e0f265ffd.i";
}
