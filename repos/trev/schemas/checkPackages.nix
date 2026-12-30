{ helpers }:
{
  version = 1;
  doc = ''
    The `checkPackages` flake output contains the packages as `nix flake check` builds them.
  '';
  roles = {
    nix-build = { };
    nix-run = { };
  };
  appendSystem = true;
  defaultAttrPath = [ ];
  # Hidden by default, as `checks` has these too
  inventory =
    output: { isLegacy = true; } // helpers.derivationsInventory "Package for checks" false output;
}
