# The packages to update, in the format that nixpkgs's
# `maintainers/scripts/update.nix` passes to `update.py`. Unlike `update.nix`,
# it never looks at nixpkgs's own packages.
{
  # The repository root, evaluated from the working tree so that path arguments
  # of update scripts (for example `copyAttrOutputToFile`) stay local instead
  # of pointing into the store.
  root,

  # Space-separated attribute names. Empty for every package that has an update
  # script.
  attrs,
}:

let
  pkgs = import <nixpkgs> { };
  inherit (pkgs.lib)
    getName
    getVersion
    splitString
    toList
    ;

  packages = import (root + "/packages.nix") { inherit pkgs; };
  names =
    if attrs == "" then
      builtins.filter (name: packages.${name} ? updateScript) (builtins.attrNames packages)
    else
      splitString " " attrs;

  # Keep in sync with the function of the same name in nixpkgs's `update.nix`.
  packageData =
    name:
    let
      package = packages.${name};
      inherit (package) updateScript;
    in
    {
      inherit (package) name;
      pname = getName package;
      oldVersion = getVersion package;
      updateScript = map toString (toList (updateScript.command or updateScript));
      supportedFeatures = updateScript.supportedFeatures or [ ];
      attrPath = updateScript.attrPath or name;
    };
in
pkgs.writeText "packages.json" (builtins.toJSON (map packageData names))
