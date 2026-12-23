final: prev: let
  inherit (final) callPackage;

  shinyblink = callPackage ./shinyblink {};
  vifino = callPackage ./vifino.nix {};
in rec {
  # TODO: More packages!
  inherit (shinyblink) ffshot ff-overlay ff-sort ff-glitch;
  inherit (vifino) artsy;

  midimonster = callPackage ./midimonster.nix {};

  # Troglobit's software
  netcalc = callPackage ./troglobit/netcalc.nix {};

  open-vmdk = callPackage ./open-vmdk.nix {};
  scsh3 = callPackage ./scsh3/package.nix {};
  nje-ii = callPackage ./nje-ii.nix {};
}
