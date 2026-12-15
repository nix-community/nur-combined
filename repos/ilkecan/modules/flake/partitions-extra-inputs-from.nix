{
  lib,
  self,
  ...
}:

let
  lib' = import ../../lib.nix { inherit lib; };

  # Returns the inputs of `flake`. This reimplements
  # https://github.com/NixOS/nix/blob/master/src/libflake/call-flake.nix with
  # support for overriding inputs with flake values.
  loadInputs =
    partitionName:
    { flake, overrides }:
    let
      lock = lib.importJSON (flake + "/flake.lock");

      nodes = lib.mapAttrs loadNode lock.nodes;
      rootNode = nodes.${lock.root};

      # `lib'.ilkecan.resolveFlakeLockNodeName` can't be used here. It returns
      # the name of a lock node, so an override would have to replace a node.
      # That fails in two cases:
      # - With `b.follows = "a"`, `a` and `b` share a node. Overriding `b`
      #   would change `a` too.
      # - With `x.inputs.bar.follows = "a/bar"` and `a` overridden, `x` would
      #   get the `bar` of the locked `a`, not the `bar` of the override.
      resolveInput =
        inputSpec:
        if lib.isString inputSpec then
          nodes.${inputSpec}
        else
          lib.foldl' (node: name: node.inputNodes.${name}) rootNode inputSpec;

      # Gives an override the minimal shape of a loaded node, so that
      # `resolveInput` can follow a path through it.
      toNode = result: {
        inputNodes = lib.mapAttrs (_: toNode) result.inputs;
        inherit result;
      };

      # Loads a lock node. `result` is the flake that the node locks, or its
      # source for a non-flake input.
      loadNode =
        name: node:
        let
          root = name == lock.root;
          # A relative path is relative to the flake that declares the input.
          relative = node.locked.type or null == "path" && !lib.hasPrefix "/" node.locked.path;
          # Only relative inputs have a parent.
          parent = resolveInput node.parent;

          sourceInfo =
            if root then
              self.sourceInfo
            else if relative then
              parent.sourceInfo
            else
              # `fetchTree` rejects `dir`.
              fetchTree (removeAttrs node.locked [ "dir" ]);
          directories = lib.filter (directory: directory != "") [
            # `dir` is a subdirectory of the relative path, so it comes second.
            (lib.optionalString relative node.locked.path)
            (node.locked.dir or "")
          ];
          outPath =
            if root then
              # `"${flake}"` would copy only this directory to the store, which
              # breaks relative inputs that lead outside it. `toString` doesn't
              # copy but drops the context.
              lib.addContextFrom self.outPath (toString flake)
            else
              (if relative then parent else sourceInfo).outPath
              + lib.concatMapStrings (directory: "/${directory}") directories;

          inputNodes =
            lib.mapAttrs (_: resolveInput) (node.inputs or { })
            // lib.optionalAttrs root (lib.mapAttrs (_: toNode) overrides);
          inputs = lib.mapAttrs (_: input: input.result) inputNodes;
        in
        {
          inherit inputNodes;
          result =
            if node.flake or true then
              lib'.ilkecan.callFlake { inherit inputs outPath sourceInfo; }
            else
              sourceInfo // { inherit outPath sourceInfo; };

          # Also expose these at top-level to make them accessible without
          # evaluating the flake's `outputs`.

          # `loadInputs` reads `inputs` of the root.
          inherit inputs;
          # A relative input reads `outPath` and `sourceInfo` of its parent.
          inherit outPath sourceInfo;
        };

      unknownOverrides = lib.attrNames (
        removeAttrs overrides (lib.attrNames (lock.nodes.${lock.root}.inputs or { }))
      );
    in
    assert lib.assertMsg (unknownOverrides == [ ])
      "`partitions.${partitionName}.extraInputsFrom.overrides` has names that are not in the `flake.lock` of `extraInputsFrom.flake`: ${lib.concatStringsSep ", " unknownOverrides}";
    rootNode.inputs;

  partitionSubmodule =
    {
      config,
      name,
      options,
      ...
    }:
    {
      options.extraInputsFrom = {
        flake = lib.mkOption {
          type = lib.types.path;
          example = lib.literalExpression "./dev";
          description = ''
            The directory of a flake whose inputs to add to the partition's `inputs`.
            It must be inside the main flake and contain a `flake.lock`.
            Unlike `extraInputsFlake`, this supports `overrides`.
          '';
        };

        overrides = lib.mkOption {
          type = with lib.types; lazyAttrsOf raw;
          default = { };
          example = lib.literalExpression "{ inherit (inputs) nixpkgs; }";
          description = ''
            Replacements for inputs of `flake`, by input name.
            The entry of an overridden input in the `flake.lock` of `flake` is ignored, including its revision and inputs.
            Applying the `follows` among those inputs would require evaluating the override again.

            It can be used to make inputs of `flake` follow the main flake's.
            A `follows` in the `flake.nix` of `flake` can't do that.
          '';
        };
      };

      config.extraInputs = lib.mkIf options.extraInputsFrom.flake.isDefined (
        loadInputs name config.extraInputsFrom
      );
    };
in
{
  options.partitions = lib.mkOption {
    type = lib.types.attrsOf (lib.types.submodule partitionSubmodule);
  };
}
