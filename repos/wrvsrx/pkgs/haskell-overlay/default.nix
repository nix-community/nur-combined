final: prev:
let
  inherit (prev) callPackage;
in
{
  # nixpkgs bumped pandoc to 3.11 while leaving haskellPackages.pandoc-crossref at 0.3.21
  pandoc-crossref = prev.pandoc-crossref_0_3_25;
  task-utils = callPackage ./task-utils { };
}
