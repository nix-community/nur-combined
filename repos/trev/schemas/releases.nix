{ helpers }:
{
  version = 1;
  doc = ''
    The `releases` flake output contains groups of packages that flake-release releases together:
    `flake-release releases.<system>.<group>`
  '';
  appendSystem = true;
  defaultAttrPath = [ ];
  # Doesn't look into the groups, since a flake only has to have what it releases for the
  # system that it releases from
  inventory =
    output:
    {
      isLegacy = true; # not actually legacy, used to hide by default
    }
    // helpers.mkChildren (
      builtins.mapAttrs (system: _: {
        forSystems = [ system ];
        what = "Package groups";
        shortDescription = "The packages that flake-release releases together";
        isFlakeCheck = false;
      }) output
    );
}
