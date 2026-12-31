{inputs, ...}: {
  imports = [inputs.treefmt-nix.flakeModule];

  perSystem = _: {
    treefmt = {
      projectRootFile = "flake.nix";

      programs = {
        # Nix.
        # keep-sorted start
        alejandra.enable = true;
        deadnix.enable = true;
        nixf-diagnose.enable = true;
        statix.enable = true;
        # keep-sorted end

        # Markdown.
        rumdl-format.enable = true;

        # Python.
        # keep-sorted start block=yes
        ruff-check = {
          enable = true;
          extendSelect = ["I"];
        };
        ruff-format.enable = true;
        # keep-sorted end

        # Shell.
        # keep-sorted start block=yes
        shellcheck = {
          enable = true;
          severity = "style";
        };
        shfmt.enable = true;
        # keep-sorted end

        # TOML.
        tombi.enable = true;

        # YAML.
        # keep-sorted start block=yes
        yamlfmt = {
          enable = true;
          settings.formatter.include_document_start = true;
        };
        yamllint.enable = true;
        # keep-sorted end

        # Any language.
        keep-sorted.enable = true;
      };

      settings = {
        global.excludes = [
          # keep-sorted start
          ".tack/*"
          # keep-sorted end
        ];
      };
    };
  };
}
