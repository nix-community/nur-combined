# Host overlay: every package of the NUR export (./nur.nix), built against the
# final package set. Add packages to nur.nix, not here.
final: _prev: import ./nur.nix {pkgs = final;}
