{
  config,
  pkgs,
  lib,
  ...
}:

let
  inherit (lib.types)
    listOf
    attrsOf
    path
    functionTo
    anything
    package
    ;
  repo = import ../. { inherit pkgs; };
  cfg = config.nagy.emacs;
  emacs = if config.services.xserver.enable then pkgs.emacs31-gtk3 else pkgs.emacs31-nox;
  emacsPackages = pkgs.emacsPackagesFor emacs;
  customEmacsPackages = emacsPackages.overrideScope (
    self: super:
    repo.emacsPackagesForScope self super
    // (builtins.mapAttrs (_name: f: f self super) cfg.extraOverrides)
  );
  mkDirectoryPackagesValues =
    paths: epkgs:
    (lib.attrValues (
      repo.lib.emacsMakeDirectoryScope {
        inherit paths epkgs;
      }
    ));
in
{
  options.nagy.emacs = {

    useEmacsOverlay = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Whether to apply the nix-community/emacs-overlay via
        `nixpkgs.overlays`.  Provides newer emacs packages than
        nixpkgs.
      '';
    };

    packageDirectories = lib.mkOption {
      type = listOf path;
      default = [ ];
    };

    extraOverrides = lib.mkOption {
      type = attrsOf anything;
      default = { };
      example = lib.literalExpression ''
        {
          magit = self: super: super.magit.overrideAttrs (old: {
            src = pkgs.fetchFromGitHub { ... };
          });
          foo-package = self: super: import ~/foo-package {
            emacsPackages = self;
          };
        }
      '';
      description = ''
        Extra Emacs package overrides.  Each value is a function
        `self: super: derivation`.  Merges across modules.
      '';
    };

    extraPackages = lib.mkOption {
      type = functionTo (listOf package);
      default = epkgs: [ ];
      example = lib.literalExpression ''
        epkgs: [
          epkgs.magit
          (epkgs.callPackage ./my-local-pkg { })
        ]
      '';
      description = ''
        Extra Emacs packages.  Receives `epkgs`, returns a list of
        derivations.  Lists from multiple modules are concatenated.
      '';
    };

  };

  config = {

    nixpkgs.overlays = lib.mkIf cfg.useEmacsOverlay [
      (import (
        builtins.fetchTree {
          # updated 2026-12-11
          # to update rev: curl -s https://api.github.com/repos/nix-community/emacs-overlay/commits/master | head -2
          # to update narHash: nix flake prefetch --json github:nix-community/emacs-overlay/<rev>
          type = "github";
          owner = "nix-community";
          repo = "emacs-overlay";
          rev = "7e94718b98bb879cc0e5b27e8d7ee0c20ea71a40";
          # Pinned, so pure evaluation works without a flake input.
          narHash = "sha256-T1viG59/l2SF33X0qPimT9HPihM5OKn98RDQc7iyRU0=";
        }
      ))
    ];

    services.emacs = {
      package = customEmacsPackages.emacs;
    };

    environment.systemPackages = [
      (customEmacsPackages.emacs.pkgs.withPackages (
        epkgs:
        [
          epkgs.treesit-grammars.with-all-grammars
        ]
        ++ (cfg.extraPackages epkgs)
        ++ (mkDirectoryPackagesValues cfg.packageDirectories epkgs)
      ))
      # perl # needed for magit cherry spinout
    ];

    # # # to allow "malloc-trim" to trim memory of emacs.
    # # # somehow it seems to work without this now.
    # (malloc-trim 0) returns nil without this. It should rather return t.
    # boot.kernel.sysctl."kernel.yama.ptrace_scope" = lib.mkForce 0;
    # at runtime: sudo sysctl -w kernel.yama.ptrace_scope=0

    # maybe only needed for remote systems
    environment.sessionVariables.TERMINFO_DIRS = [
      # "${pkgs.emacs.pkgs.ghostel}/share/emacs/site-lisp/elpa/ghostel-${pkgs.emacs.pkgs.ghostel.version}/etc/terminfo"
    ];
  };
}
