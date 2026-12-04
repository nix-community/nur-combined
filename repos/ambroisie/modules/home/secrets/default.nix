{ config, inputs, lib, ... }:

{
  imports = [
    inputs.agenix.homeManagerModules.age
  ];

  config.age = {
    secrets =
      let
        toName = lib.removeSuffix ".age";
        toSecret = name: { ... }: {
          file = ./. + "/${name}";
        };
        convertSecrets = n: v: lib.nameValuePair (toName n) (toSecret n v);
        secrets = import ./agenix-rules.nix;
      in
      lib.mapAttrs' convertSecrets secrets;

    identityPaths = [
      "${config.xdg.dataHome}/age/agenix"
    ];
  };
}
