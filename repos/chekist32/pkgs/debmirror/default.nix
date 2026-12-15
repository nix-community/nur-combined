{ pkgs }:
{
  debmirror = pkgs.callPackage ./package.nix { };
}
