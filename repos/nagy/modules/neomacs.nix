{
  config,
  lib,
  pkgs,
  ...
}:

let
  repo = import ../. { inherit pkgs; };
  neomacs = repo.neomacs-custom-build;
  # Neomacs supports GNU dynamic modules but does not install the GNU header.
  neomacsWithHeaders = pkgs.symlinkJoin {
    name = "neomacs-emacs-compat-${neomacs.version}";
    paths = [ neomacs ];
    postBuild = ''
      mkdir -p "$out/include"
      ln -s ${pkgs.emacs31-nox}/include/emacs-module.h "$out/include/emacs-module.h"
    '';
    passthru = neomacs.passthru or { };
    meta = neomacs.meta;
  };
  neomacsPackages = pkgs.emacsPackagesFor neomacsWithHeaders;
  customNeomacsPackages = neomacsPackages.overrideScope (
    self: super:
    let
      packages =
        repo.emacsPackagesForScope self super
        // (builtins.mapAttrs (_name: f: f self super) config.nagy.emacs.extraOverrides);
    in
    lib.mapAttrs (
      name: pkg:
      if
        builtins.elem name [
          "brush"
          "gitoxide"
        ]
      then
        pkg.overrideAttrs (_: {
          doCheck = false;
        })
      else
        pkg
    ) packages
  );
  mkDirectoryPackagesValues =
    paths: epkgs:
    lib.attrValues (
      repo.lib.emacsMakeDirectoryScope {
        inherit paths epkgs;
      }
    );
  bundled = customNeomacsPackages.withPackages (
    epkgs:
    [
      epkgs.magit
      epkgs.evil
      (epkgs.treesit-grammars.with-grammars (
        grammars:
        lib.filter (g: !(g.meta.broken or false)) (builtins.attrValues grammars)
        ++ [ config.nagy.blood.treeSitterGrammar ]
      ))
    ]
    ++ (mkDirectoryPackagesValues (config.nagy.emacs.packageDirectories or [ ]) epkgs)
    ++ (config.nagy.emacs.extraPackages epkgs)
  );

  # withPackages wraps every executable from the editor package, including the
  # GNU Emacs compatibility symlinks. Drop them so GNU Emacs keeps the emacs,
  # emacs-<version>, and emacsclient names in the system profile.
  neomacsWithPackages =
    pkgs.runCommand "neomacs-with-packages-${neomacs.version}"
      {
        inherit (bundled) meta;
      }
      ''
        mkdir -p "$out"
        cp -a ${bundled}/. "$out"/
        chmod -R u+w "$out"
        rm \
          "$out/bin/emacs" \
          "$out/bin/emacs-${neomacs.gnuEmacsVersion}" \
          "$out/bin/emacsclient" \
          "$out/bin/.emacs-wrapped" \
          "$out/bin/.emacs-${neomacs.gnuEmacsVersion}-wrapped" \
          "$out/bin/.emacsclient-wrapped"
      '';
in
{
  config.environment.systemPackages = [
    neomacsWithPackages
  ];
}
