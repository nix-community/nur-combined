{ lib, markUnbroken }:
final: prev:
let
  inherit (prev) callPackage;
in
{
  # nixpkgs bumped pandoc to 3.11 while leaving haskellPackages.pandoc-crossref at 0.3.21
  # and marked pandoc-crossref_0_3_25 broken in an automated sweep even though it builds cleanly.
  pandoc-crossref =
    assert lib.assertMsg (lib.versionOlder prev.pandoc-crossref.version "0.3.25")
      "Upstream haskellPackages.pandoc-crossref is now ${prev.pandoc-crossref.version}; remove the pandoc-crossref_0_3_25 override.";
    assert lib.assertMsg (prev.pandoc-crossref_0_3_25.meta.broken or false
    ) "Upstream haskellPackages.pandoc-crossref_0_3_25 is no longer marked broken; drop markUnbroken.";
    markUnbroken prev.pandoc-crossref_0_3_25;
  task-utils = callPackage ./task-utils { };
}
