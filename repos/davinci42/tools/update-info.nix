{
  name,
  root ? ../.,
  pkgs ? (builtins.getFlake (toString root)).inputs.nixpkgs.legacyPackages.${builtins.currentSystem},
}:
let
  package = (import root { inherit pkgs; }).${name};
  script = package.updateScript;
in
{
  command = map toString (pkgs.lib.toList (script.command or script));
  inherit (package) version;
}
