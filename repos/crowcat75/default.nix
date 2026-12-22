{
  pkgs ? import <nixpkgs> { },
}:

{
  # NUR enumerates module paths without a package set.
  homeModules = import ./home;

  nem = pkgs.haskellPackages.callPackage ./nem/package.nix { nixExecutable = pkgs.nix; };
  r2dec = pkgs.callPackage ./pkgs/r2dec { };
  r2ghidra = pkgs.callPackage ./pkgs/r2ghidra { };
  weg-fm = pkgs.callPackage ./pkgs/weg-fm { };
  jscpd = pkgs.callPackage ./pkgs/jscpd/package.nix { };
}
