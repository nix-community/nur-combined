{
  ...
}:

{
  imports = [
    ./apps/ci.nix
    ./apps/nix-fast-build.nix
    ./apps/nur-eval.nix
    ./apps/update
    ./apps/update-inputs.nix
  ];

  perSystem =
    { config, ... }:
    {
      apps.default = config.apps.ci;
    };
}
