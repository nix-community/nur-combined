{ pkgs }:
{
  abnt2ext-nixos = import ./nixos.nix { inherit pkgs; };
  abnt2ext-home-manager = import ./home-manager.nix { inherit pkgs; };
}
