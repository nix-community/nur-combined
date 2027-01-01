{ lib, modulesPath, ... }: {
  imports = [
    ./common
    "${modulesPath}/installer/cd-dvd/installation-cd-minimal.nix"
  ];
  # Python 3.14.11 fails to build its HTML documentation.
  documentation.doc.enable = lib.mkForce false;
  # isoImage.isoBaseName = "nixos-shel-installer";
}
