{ pkgs }:

# `lib` is a special NUR attribute: it is read together with the modules, in the
# mode where the repository is imported with a throwing `pkgs`.  A library that
# forces `pkgs` merely by being *read* would take the whole module set down with
# it, so the package-set-dependent part only exists when there is a package set.
#
# Functions that need a package set should take it as an argument of the
# function itself rather than closing over `pkgs`.
let
  hasPkgs = (builtins.tryEval pkgs.lib).success;
in
if hasPkgs then
  with pkgs.lib;
  {
    # Add your library functions here
    #
    # hexint = x: hexvals.${toLower x};
  }
else
  { }
