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
      };
    };
}
