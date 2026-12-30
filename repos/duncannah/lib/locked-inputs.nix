# Use flake-compat to load the same pinned inputs that Nix supplies when evaluating flake.nix
let
  lock = builtins.fromJSON (builtins.readFile ../flake.lock);
  xrNode = lock.nodes.${lock.nodes.${lock.root}.inputs.nixpkgs-xr};
  inherit (lock.nodes.${xrNode.inputs.flake-compat}.locked) url narHash;
  flakeCompat = builtins.fetchTarball {
    inherit url;
    sha256 = narHash;
  };
in
(import flakeCompat { src.outPath = ../.; }).outputs.inputs
