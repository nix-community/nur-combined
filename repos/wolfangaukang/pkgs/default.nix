{ pkgs }:

let
  inherit (pkgs) callPackage;
  callPythonPackage = pkgs.python3Packages.callPackage;

in
{
  access-undenied-aws = callPythonPackage ./access-undenied-aws { };
  burpsuite = callPackage ./burpsuite/ce.nix { };
  burpsuite-pro = callPackage ./burpsuite/pro.nix { };
  clair-scanner = callPackage ./clair-scanner { };
  iptvnator = callPackage ./iptvnator { };
  mkat = callPackage ./mkat { };
  mudita-center = callPackage ./mudita-center { };
  npm-groovy-lint = callPackage ./npm-groovy-lint {
    java = pkgs.jdk17; # default version installed
  };
  simplerisk-assume-role = callPythonPackage ./simplerisk-assume-role { };
  tal-chorus-lx = callPackage ./tal-chorus-lx { };
  upwork-wayland = callPythonPackage ./upwork-wayland { };
  xmouseless = callPackage ./xmouseless { };
}
