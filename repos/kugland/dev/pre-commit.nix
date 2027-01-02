{ inputs, ... }:
{
  imports = [ inputs.git-hooks-nix.flakeModule ];

  perSystem =
    { config, ... }:
    {
      pre-commit.settings.hooks = {
        deadnix.enable = true;
        nixfmt.enable = true;
        ruff.enable = true;
        ruff-format.enable = true;
        prettier = {
          enable = true;
          # Same scope as the formatter in flake.nix.
          files = "\\.md$";
        };
        shfmt = {
          enable = true;
          # shfmt ignores .editorconfig if it gets any formatting flags.
          settings = {
            language-dialect = null;
            simplify = false;
          };
        };
        statix.enable = true;
      };

      # nix develop .#pre-commit
      devShells.pre-commit = config.pre-commit.devShell;
    };
}
