{
  description = "Nix packages and Home Manager toolchains for x86_64-linux";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { nixpkgs, home-manager, ... }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
      repo = import ./. { inherit pkgs; };
    in
    {
      packages.${system} = {
        inherit (repo)
          nem
          r2dec
          r2ghidra
          jscpd
          weg-fm
          ;
      };
      homeManagerModules = repo.homeModules;
      checks.${system}.home-manager =
        (import ./checks/home-manager.nix {
          inherit pkgs home-manager;
          modules = repo.homeModules;
        }).evaluation;
    };
}
