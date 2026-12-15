{
  lib,
  lib',
  self,
  ...
}:

let
  name = "check-upstream-status";

  upstreamStatus = lib.importTOML "${self}/upstream-status.toml";

  pkgNames = lib.attrNames (lib.readDir "${self}/packages");
  tomlNames = lib.attrNames upstreamStatus;

  missingFromToml = lib.subtractLists tomlNames pkgNames;
  staleInToml = lib.subtractLists pkgNames tomlNames;

  mergedWithoutRemoveAfter = lib.filter (
    name:
    let
      us = upstreamStatus.${name};
    in
    us.merged or false && !(us ? removeAfter)
  ) tomlNames;

  overdueRemovals = lib.filter (
    name:
    lib.trivial.oldestSupportedRelease > upstreamStatus.${name}.removeAfter or lib'.ilkecan.INFINITY
  ) tomlNames;
in
{
  perSystem =
    { pkgs, ... }:
    {
      checks.${name} = pkgs.runCommand name { } (
        assert lib.assertMsg (missingFromToml == [ ]) ''
          Missing `upstream-status.toml` entries for: ${lib.concatStringsSep ", " missingFromToml}
          Add a (possibly empty) `[name]` section for each directory under `./packages`.
        '';
        assert lib.assertMsg (staleInToml == [ ]) ''
          `upstream-status.toml` has entries with no corresponding `./packages` directory: ${lib.concatStringsSep ", " staleInToml}
          Remove these sections, or restore the package if this was accidental.
        '';
        assert lib.assertMsg (mergedWithoutRemoveAfter == [ ]) ''
          These packages are `merged` but have no `removeAfter` set: ${lib.concatStringsSep ", " mergedWithoutRemoveAfter}
          Add a `removeAfter` release to schedule removal.
        '';
        assert lib.assertMsg (overdueRemovals == [ ]) ''
          These packages are past their `removeAfter` release EOL: ${lib.concatStringsSep ", " overdueRemovals}
          Delete the `./packages/<name>` directory and its `upstream-status.toml` entry.
        '';
        ''
          touch $out
        ''
      );
    };
}
