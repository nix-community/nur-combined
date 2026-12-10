{
  lib,
  ...
}:

let
  name = "check-pre-commit";
in
{
  perSystem =
    { config, ... }:
    {
      # Skips the hooks that run Nix, which is not available in the build
      # sandbox. The checks named after them verify their files during
      # evaluation instead.
      checks.${name} = config.pre-commit.settings.run.overrideAttrs {
        inherit name;
        env.SKIP = lib.concatStringsSep "," [
          "package-platforms"
        ];
      };
    };
}
