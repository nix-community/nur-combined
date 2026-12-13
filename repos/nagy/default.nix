{
  pkgs ? import <nixpkgs> { },
  lib ? pkgs.lib,
  callPackage ? pkgs.callPackage,
  # Legacy NIX_PATH lookups live in this file only.  Flake callers pass
  # explicit values, so their evaluation stays pure.
  nur ? import <nur> {
    inherit pkgs;
    nurpkgs = pkgs;
    repoOverrides = {
      nagy = import ./. { inherit pkgs; };
    };
  },
  dot ? <dot>,
  # Legacy NIX_PATH lookup: `-I local-module=...` sets this argument.
  localModule ?
    if builtins.elem "local-module" (map (x: x.prefix) builtins.nixPath) then <local-module> else null,
}:

let
  packages = lib.packagesFromDirectoryRecursive {
    directory = ./pkgs/by-name;
    callPackage = callPackage;
  };

  # ./pkgs/emacs-packages against the caller's Emacs scope; `super' is the
  # unmodified set, for files that patch a nixpkgs package.
  emacsPackagesForScope =
    epkgs: super:
    lib.removeAttrs
      (lib.packagesFromDirectoryRecursive {
        directory = ./pkgs/emacs-packages;
        callPackage = epkgs.callPackage;
        newScope =
          scope:
          lib.callPackageWith (
            pkgs
            // epkgs
            // scope
            // {
              inherit super;
              # Upstream recipe pinned once, so the packages here carry no copy
              # of it; the header's `Package-Requires` resolve in the merged set.
              mkEmacsPackage =
                args:
                (builtins.getFlake "github:nagy/common/2634c23eaab6279462b74ad396b3f127f7137937").lib.mkEmacsPackage
                  (
                    args
                    // {
                      inherit pkgs;
                      packageRequiresScope = epkgs // scope;
                    }
                  );
            }
          );
      })
      [
        "callPackage"
        "newScope"
        "overrideScope"
        "packages"
      ];
in
packages
// {
  # Needs private inputs, so this file does not live in ./pkgs/by-name.
  my-build-env = callPackage ./pkgs/my-build-env.nix {
    inherit
      nur
      dot
      localModule
      ;
  };

  # Hello-world build env: the smallest mkBuildEnv call.
  my-sandbox-build-env = callPackage ./pkgs/my-sandbox-build-env.nix { inherit localModule nur; };

  # Extras
  lib = lib.foldr lib.mergeAttrs { } (
    map (x: import x { inherit pkgs; })
      # fileset
      (lib.filesystem.listFilesRecursive ./lib)
  );

  modules = lib.listToAttrs (
    map (x: {
      name = lib.removeSuffix ".nix" (baseNameOf x);
      value = x;
    }) (lib.filesystem.listFilesRecursive ./modules)
  );

  # System configurations, discovered like modules/.  Each file is a
  # function, so callers supply pkgs, nur and dot before importing it as a
  # NixOS module.
  configs = lib.listToAttrs (
    map (x: {
      name = lib.removeSuffix ".nix" (baseNameOf x);
      value = x;
    }) (lib.filesystem.listFilesRecursive ./configs)
  );

  qemuImages = lib.recurseIntoAttrs (callPackage ./pkgs/qemu-images { });

  python3Packages = lib.recurseIntoAttrs (
    lib.packagesFromDirectoryRecursive {
      directory = ./pkgs/python3-packages;
      callPackage = pkgs.python3Packages.callPackage;
      newScope = pkgs.python3Packages.newScope;
    }
  );

  inherit emacsPackagesForScope;

  emacsPackages = emacsPackagesForScope pkgs.emacs.pkgs pkgs.emacs.pkgs;

  systemBuilder = import <nixpkgs/nixos/lib/eval-config.nix> {
    specialArgs = { inherit nur; };
    modules = [ <nixos-config> ];
  };

  systemBuilderLiveCD = import <nixpkgs/nixos/lib/eval-config.nix> {
    specialArgs = { inherit nur; };
    modules = [
      (
        { modulesPath, ... }:
        {
          imports = [ "${modulesPath}/installer/cd-dvd/installation-cd-base.nix" ];
          isoImage.squashfsCompression = "zstd -Xcompression-level 3";
        }
      )
      <nixos-config>
    ];
  };

}
