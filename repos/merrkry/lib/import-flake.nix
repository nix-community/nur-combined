# Evaluate a fetchFromGitHub archive with its locked inputs, without building src.
let
  lock = builtins.fromJSON (builtins.readFile ../flake.lock);
  compat = lock.nodes.${lock.nodes.root.inputs.flake-compat}.locked;
  flakeCompat = import (
    builtins.fetchTarball {
      url = "https://github.com/${compat.owner}/${compat.repo}/archive/${compat.rev}.tar.gz";
      sha256 = compat.narHash;
    }
  );
in
src:
(flakeCompat {
  src = builtins.fetchTarball {
    inherit (src) url;
    sha256 = src.outputHash;
  };
}).outputs
