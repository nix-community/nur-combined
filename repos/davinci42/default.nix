{
  pkgs ? (builtins.getFlake (toString ./.)).inputs.nixpkgs.legacyPackages.${builtins.currentSystem},
}:
let
  fetchGithubRelease = pkgs.callPackage ./pkgs/fetch-github-release.nix { };
in
{
  ardia-cli = pkgs.callPackage ./pkgs/ardia-cli { inherit fetchGithubRelease; };
  basic-memory = pkgs.callPackage ./pkgs/basic-memory { };
  fluxdown-server = pkgs.callPackage ./pkgs/fluxdown-server { inherit fetchGithubRelease; };
  ksud = pkgs.callPackage ./pkgs/ksud { inherit fetchGithubRelease; };
  magpie = pkgs.callPackage ./pkgs/magpie { inherit fetchGithubRelease; };
  mobilecli = pkgs.callPackage ./pkgs/mobilecli { inherit fetchGithubRelease; };
  mnamer-rs = pkgs.callPackage ./pkgs/mnamer-rs { };
  nixosModules = {
    fluxdown = ./modules/fluxdown.nix;
    magpie = ./modules/magpie-nixos.nix;
  };
  darwinModules = {
    magpie = ./modules/magpie-darwin.nix;
  };
  homeManagerModules = {
    magpie = ./modules/magpie-home.nix;
  };
}
