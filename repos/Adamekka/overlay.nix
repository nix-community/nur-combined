# Adds these packages to nixpkgs without the NUR namespace.
_: prev: import ./default.nix { pkgs = prev; }
