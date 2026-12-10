{
  inputs,
  ...
}:

{
  perSystem =
    { system, ... }:
    {
      _module.args.pkgs = import inputs.nixpkgs {
        inherit system;
        # Unlike the main flake's `pkgs`, these allow unfree packages, so that
        # the checks build them in pure evaluation mode.
        config.allowUnfree = true;
        # nixpkgs's `lib` output carries the same version info as its
        # `legacyPackages.<system>.lib`. A package that embeds `lib.version`
        # then gets the same derivation as for consumers.
        overlays = [ (_: _: { inherit (inputs.nixpkgs) lib; }) ];
      };
    };
}
