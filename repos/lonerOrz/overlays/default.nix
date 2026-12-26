# nixf 2.9.4 does not recognise builtins.getFlake; fetchTree resolves locked inputs.
let
  lock = builtins.fromJSON (builtins.readFile ../flake.lock);
  sources = builtins.mapAttrs (
    _: target: fetchTree lock.nodes.${target}.locked
  ) lock.nodes.root.inputs;
in
[
  (import sources.rust-overlay)

  (final: prev: {
    nixpakApp = import ../lib/nixpak-apps {
      nixpak = {
        lib.nixpak = import (sources.nixpak + "/modules");
      };
      lib = final.lib;
      pkgs = final;
    };
  })
]
