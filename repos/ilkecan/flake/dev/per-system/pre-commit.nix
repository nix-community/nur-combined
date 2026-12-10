{
  ...
}:

let
  flakeModules = (import ../../../modules).flake;
in
{
  imports = [
    flakeModules.flint-git-hook
  ];

  perSystem =
    { config, pkgs, ... }:
    {
      pre-commit = {
        # Replaced by `checks.check-pre-commit`, which skips the hooks that run
        # Nix.
        check.enable = false;
        settings = {
          package = pkgs.prek;
          hooks = {
            comrak.enable = true;
            deadnix.enable = true;
            flint = {
              enable = true;
              # Reuses this flake's evaluation of the package.
              package = config.packages.flake-input-linter;
            };
            nil.enable = true;
            nixf-diagnose.enable = true;
            nixfmt.enable = true;
            package-platforms = config.packagePlatforms.gitHook;
          };
        };
      };
    };
}
