{
  pkgs ? import <nixpkgs> { },
}:

{
  # Let nix-update change the source pin before importing its packaging.
  delta-bin = pkgs.stdenvNoCC.mkDerivation (finalAttrs: {
    __structuredAttrs = true;
    strictDeps = true;
    pname = "delta-bin";
    inherit (pkgs.callPackage ./source.nix { }) version src;
  });
}
