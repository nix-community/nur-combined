{
  pkgs ? import <nixpkgs> { },
}:

let
  callPackage = pkgs.newScope {
    maintainer = {
      github = "Adamekka";
      githubId = 68786400;
      name = "Adamekka";
    };
  };
in
{
  alvr-git = callPackage ./pkgs/alvr-git { };
  chatgpt = callPackage ./pkgs/chatgpt { };
  curseforge = callPackage ./pkgs/curseforge { };
  etterna = callPackage ./pkgs/etterna { };
  gdstash = callPackage ./pkgs/gdstash { };
  github-desktop = callPackage ./pkgs/github-desktop {
    # As an overlay, callPackage would pass this package to itself instead of the original.
    inherit (pkgs) github-desktop;
  };
  linux-wallpaperengine-git = callPackage ./pkgs/linux-wallpaperengine-git { };
  lunar-tear = callPackage ./pkgs/lunar-tear { };
  rpcs3-git = callPackage ./pkgs/rpcs3-git { };
  wondershaper = callPackage ./pkgs/wondershaper { };
}
