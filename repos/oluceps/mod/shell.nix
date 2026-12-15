{ ... }:
{
  perSystem =
    { pkgs, config, ... }:
    {
      devShells.default = pkgs.mkShell {
        shellHook = config.pre-commit.installationScript;
        inputsFrom = [ config.flake-root.devShell ];
        env.GIT_DEFAULT_HASH = "sha1";
        buildInputs = with pkgs; [
          just
          rage
          b3sum
          nushell
          # radicle-node
        ];
      };

    };
}
