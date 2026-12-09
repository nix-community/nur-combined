{ pkgs ? import <nixpkgs> {}}: {
  vieb = pkgs.callPackage ./package.nix { electron = pkgs.electron_45 or pkgs.electron; };
}
