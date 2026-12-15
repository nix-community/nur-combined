{
  flake-parts-lib,
  inputs,
  lib,
  self,
  ...
}:

let
  name = "nixpkgs-vet";

  # The fields of `AttributeSet` in nixpkgs-vet's `eval.nix`. Kept in sync so
  # that a field added upstream is not ignored silently.
  knownFields = [
    "cargo_system_libs_enabled"
    "is_derivation"
    "strict_deps"
    "structured_attrs"
    "uses_license_list"

    # Meaningless outside nixpkgs.
    "is_same_scope_call_package"
  ];

  # Unlike nixpkgs-vet, the checks also fail on existing problems.
  rules = {
    # NPV-101
    derivation = {
      hasProblem = attrInfo: !attrInfo.is_derivation;
      mkMessage = pkgName: file: ''
        - ${pkgName}: This attribute defined in ${file} is not a derivation.
      '';
    };

    # NPV-164
    strict-deps = {
      hasProblem = attrInfo: attrInfo.is_derivation && !attrInfo.strict_deps;
      mkMessage = pkgName: file: ''
        - Attribute `${pkgName}` has `strictDeps` unset or set to `false`.
          Please enable `strictDeps = true;` in ${file}.
      '';
    };

    # NPV-166
    structured-attrs = {
      hasProblem = attrInfo: attrInfo.is_derivation && !attrInfo.structured_attrs;
      mkMessage = pkgName: file: ''
        - Attribute `${pkgName}` has `__structuredAttrs` unset or set to `false`.
          Please enable `__structuredAttrs = true;` in ${file}.
      '';
    };

    # NPV-168
    license-expression = {
      hasProblem = attrInfo: attrInfo.is_derivation && attrInfo.uses_license_list;
      mkMessage = pkgName: file: ''
        - Attribute `${pkgName}` uses a list for `meta.license`.
          Please use a single license, or combine licenses with `lib.licenses.OR` or `lib.licenses.AND` in ${file}.
      '';
    };

    # NPV-177
    cargo-system-libs = {
      hasProblem = attrInfo: attrInfo.is_derivation && attrInfo.cargo_system_libs_enabled;
      mkMessage = pkgName: file: ''
        - Attribute `${pkgName}` sets `dontCargoUseSystemLibs` to `true`.
          Please remove this and link to the nixpkgs-provided library, or if this is truly not possible,
          please add a target fix for the specific library that needs to be allowed in ${file}.

          `dontCargoUseSystemLibs` is for out-of-tree usage, and is not allowed within Nixpkgs.
      '';
    };
  };
in
{
  options.perSystem = flake-parts-lib.mkPerSystemOption (
    { config, ... }:
    let
      cfg = config.nixpkgsVet;
    in
    {
      options.nixpkgsVet = {
        enable = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = ''
            Whether to add a check `check-${name}-<rule>` for each nixpkgs-vet rule in `rules`.
            Evaluating the checks writes a file to the Nix store, so it can fail in read-only evaluation such as `nix eval --read-only`.
          '';
        };

        source = lib.mkOption {
          type = lib.types.path;
          default = inputs.nixpkgs-vet;
          defaultText = lib.literalExpression "inputs.nixpkgs-vet";
          description = ''
            The source of nixpkgs-vet.
            Its `src/eval.nix` evaluates `packages`, so that the checks follow nixpkgs-vet's own logic.
          '';
        };

        packages = lib.mkOption {
          # `raw` so that checking the type does not force the packages.
          type = with lib.types; lazyAttrsOf raw;
          example = lib.literalExpression "{ inherit (config.legacyPackages) foo bar; }";
          description = ''
            The packages to check.
            Packages that are unavailable on this system can fail to evaluate, so leave them out.
          '';
        };

        packageFile = lib.mkOption {
          type = with lib.types; functionTo str;
          default =
            pkgName:
            lib.removePrefix "${self}/" (
              lib.head (lib.splitString ":" (cfg.packages.${pkgName}.meta.position or "«unknown-file»"))
            );
          defaultText = lib.literalMD "The file in the package's `meta.position` relative to the flake, or `«unknown-file»` when it is unset";
          example = lib.literalExpression ''name: "packages/''${name}/package.nix"'';
          description = ''
            The file that defines the package with the given name, for error messages.
          '';
        };

        rules = lib.genAttrs (lib.attrNames rules) (
          rule:
          lib.mkOption {
            type = lib.types.bool;
            default = true;
            description = ''
              Whether to add the check `check-${name}-${rule}`.
            '';
          }
        );

        evaluated = lib.mkOption {
          # `raw` because only this module sets it, and a type check would only
          # slow down evaluation.
          type = lib.types.raw;
          internal = true;
          readOnly = true;
          description = ''
            For each of `packages`, the information that nixpkgs-vet's `src/eval.nix` collects about it.
          '';
        };
      };
    }
  );

  config.perSystem =
    { config, pkgs, ... }:
    let
      cfg = config.nixpkgsVet;

      # The information that nixpkgs-vet's `eval.nix` collects about each of
      # `packages`.
      evalNixpkgsVet =
        packages:
        let
          names = lib.attrNames packages;
          result =
            scopedImport
              {
                # Return `packages` instead of instantiating nixpkgs.
                #
                # `eval.nix` uses `pkgs.lib`.
                import = _: _: packages // { inherit lib; };
              }
              "${cfg.source}/src/eval.nix"
              {
                attrsPath = builtins.toFile "attrs.json" (builtins.toJSON names);
                nixpkgsPath = null;
              };
          attributes = lib.listToAttrs (
            map (entry: lib.nameValuePair (lib.elemAt entry 0) (lib.elemAt entry 1)) result
          );
        in
        # Iterate over the package names to skip the `lib` added above.
        lib.genAttrs names (
          pkgName:
          let
            variant = attributes.${pkgName}.ByName.Existing.attribute_variant;
          in
          # `eval.nix` inspects only attribute sets. Anything else is not a
          # derivation.
          if variant ? NonAttributeSet then { is_derivation = false; } else variant.AttributeSet
        );

      mkCheck =
        rule:
        { hasProblem, mkMessage }:
        let
          checkName = "check-${name}-${rule}";
          withProblem = lib.attrNames (
            lib.filterAttrs (
              pkgName: attrInfo:
              builtins.addErrorContext "while checking nixpkgs-vet's rule '${rule}' for package '${pkgName}'" (
                hasProblem attrInfo
              )
            ) cfg.evaluated
          );
        in
        lib.nameValuePair checkName (
          pkgs.runCommand checkName { } (
            assert lib.assertMsg (withProblem == [ ]) (
              lib.concatMapStrings (pkgName: mkMessage pkgName (cfg.packageFile pkgName)) withProblem
            );
            ''
              touch $out
            ''
          )
        );
    in
    lib.mkIf cfg.enable {
      nixpkgsVet.evaluated =
        let
          fields = lib.attrNames (evalNixpkgsVet { probe = { }; }).probe;
          added = lib.subtractLists knownFields fields;
          removed = lib.subtractLists fields knownFields;
        in
        assert lib.assertMsg (added == [ ] && removed == [ ]) ''
          The fields of nixpkgs-vet's `eval.nix` differ from those that the flake module `${name}` knows.
          Added: ${lib.concatStringsSep ", " added}
          Removed: ${lib.concatStringsSep ", " removed}
        '';
        evalNixpkgsVet cfg.packages;

      checks = lib.mapAttrs' mkCheck (lib.filterAttrs (rule: _: cfg.rules.${rule}) rules);
    };
}
