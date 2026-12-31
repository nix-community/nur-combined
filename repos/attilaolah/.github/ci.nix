import ../default.nix {
  pkgs = import <nixpkgs> {
    config.allowUnfree = true;
  };
}
