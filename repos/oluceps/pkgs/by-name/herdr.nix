{
  callPackage,
  lib,
  path,
}:
let
  # Import the original definition directly to avoid recursing through this overlay.
  herdr = callPackage "${path}/pkgs/by-name/he/herdr/package.nix" { };
  patch = ../patches/fcitx5-prefix-niri.patch;
in
assert lib.assertMsg (
  herdr.version == "0.9.5"
) "Rebase the Fcitx5 prefix patch before updating Herdr";
herdr.overrideAttrs (old: {
  patches = (old.patches or [ ]) ++ [ patch ];
})
