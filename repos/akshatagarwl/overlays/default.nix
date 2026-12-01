{
  # Adds every package in this repository to nixpkgs.
  default = final: _prev: removeAttrs (import ../default.nix {pkgs = final;}) ["lib" "nixosModules" "overlays"];
}
