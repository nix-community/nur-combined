let
  source = import ../pkgs/skillx/source.nix;
  # Module imports must not depend on pkgs, which Home Manager defines later.
  src = builtins.fetchTarball {
    url = "https://github.com/${source.owner}/${source.repo}/archive/${source.rev}.tar.gz";
    sha256 = source.hash;
  };
in
{ pkgs, ... }:
let
  package = pkgs.callPackage ../pkgs/skillx { };
in
{
  imports = [
    (import "${src}/nix/home-module.nix" {
      packages.${pkgs.stdenv.hostPlatform.system}.skillx = package;
    })
  ];
}
