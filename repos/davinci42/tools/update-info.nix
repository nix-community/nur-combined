{
  name,
  root ? ../.,
  pkgs ? (builtins.getFlake (toString root)).inputs.nixpkgs.legacyPackages.${builtins.currentSystem},
}:
let
  packages = import root { inherit pkgs; };
  package = pkgs.lib.attrByPath (pkgs.lib.splitString "." name) null packages;
  script = package.updateScript;
  attrPath = script.attrPath or name;
  target = pkgs.lib.attrByPath (pkgs.lib.splitString "." attrPath) null packages;
  snapshot = pkgs.lib.hasInfix "unstable" target.version;
in
{
  command = map toString (pkgs.lib.toList (script.command or script));
  inherit snapshot;
  env = {
    UPDATE_NIX_NAME = target.name;
    UPDATE_NIX_PNAME = target.pname;
    UPDATE_NIX_OLD_VERSION = target.version;
    UPDATE_NIX_ATTR_PATH = attrPath;
  };
  identity = if snapshot && target.src ? rev then target.src.rev else target.version;
}
