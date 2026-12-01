{
  description = "Eddocu: edit PDF, Word and PowerPoint documents (proprietary, unfree)";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs { inherit system; config.allowUnfreePredicate = pkg: nixpkgs.lib.getName pkg == "eddocu"; };
    in
    {
      packages.${system} = {
        eddocu = pkgs.callPackage ./pkgs/eddocu { };
        default = self.packages.${system}.eddocu;
      };
      overlays.default = import ./overlay.nix;
    };
}
