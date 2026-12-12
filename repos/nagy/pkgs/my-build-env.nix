{
  pkgs ? import <nixpkgs> { },
  lib ? pkgs.lib,
  # Full NUR closure.  Required: modules/firefox.nix reads
  # nur.repos.rycee.firefox-addons.
  nur,
  # Private dotfiles tree.  Supplies (pkgs.callPackage dot).bin and dot/emacs.
  dot,
  # Optional extra NixOS module, for example a host-specific one.
  localModule ? null,
  # Flake inputs for the modules, for example flakes.emacs-bruvtab.  Empty
  # means NIX_PATH-free fallback to builtins.getFlake inside each module.
  flakes ? { },
}:

let
  self = import ./.. { inherit pkgs nur; };
  # From the flake input, or fetched directly so this file also works from
  # `nix-build`.
  flakes' = flakes // {
    jsonrpc-httpproxy = flakes.jsonrpc-httpproxy or (builtins.getFlake "github:nagy/jsonrpc-httpproxy");
  };
in
self.lib.mkBuildEnv {
  # Names the build env, its env.sh and the store path wrapping both.
  name = "my-build-env";
  # Module arguments the imported modules expect.
  specialArgs = {
    inherit nur;
    flakes = flakes';
  };
  # Same system configuration that flake.nixosConfigurations.my-build-env
  # builds, so the environment cannot drift from it.
  module = {
    imports = [
      (import ../configs/my-build-env.nix {
        inherit pkgs nur dot;
        flakes = flakes';
      })
    ]
    ++ lib.optional (localModule != null) localModule;
  };
}
