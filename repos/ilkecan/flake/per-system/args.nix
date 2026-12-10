{
  inputs,
  lib,
  lib',
  ...
}:

{
  perSystem =
    { system, ... }:
    {
      # Top-level module arguments are not visible in `perSystem`.
      _module.args.lib' = lib';
      # `mkDefault` lets the `dev` partition replace it.
      _module.args.pkgs = lib.mkDefault inputs.nixpkgs.legacyPackages.${system};
    };
}
