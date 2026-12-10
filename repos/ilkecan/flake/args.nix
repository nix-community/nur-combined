{
  lib,
  self,
  ...
}:

{
  _module.args.lib' = import "${self}/lib.nix" { inherit lib; };
}
