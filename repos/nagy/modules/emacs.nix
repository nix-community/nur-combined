{
  config,
  pkgs,
  lib,
  flakes ? { },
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
    (
      repo.emacsPackages # add all packages from this repository
      // {

        tired =
          (flakes.tired or (builtins.getFlake "github:nagy/tired"))
          .packages.${pkgs.stdenv.hostPlatform.system}.default.override
            {
              emacs = self.emacs;
            };

        bruvtab =
          (flakes.emacs-bruvtab or (builtins.getFlake "github:nagy/emacs-bruvtab"))
          .packages.${pkgs.stdenv.hostPlatform.system}.bruvtab.override
            {
              emacs = self.emacs;
            };

        buffer-url =
          (flakes.emacs-buffer-url or (builtins.getFlake "github:nagy/emacs-buffer-url"))
          .packages.${pkgs.stdenv.hostPlatform.system}.default.override
            {
              emacs = self.emacs;
            };

        git-bug =
          (flakes.emacs-git-bug or (builtins.getFlake "github:nagy/emacs-git-bug"))
          .packages.${pkgs.stdenv.hostPlatform.system}.default.override
            {
              emacs = self.emacs;
            };

        ipfs-modes =
          (flakes.emacs-ipfs-modes or (builtins.getFlake "github:nagy/emacs-ipfs-modes"))
          .packages.${pkgs.stdenv.hostPlatform.system}.default.override
            {
              emacs = self.emacs;
            };

        openstack =
          (flakes.emacs-openstack-modes or (builtins.getFlake "github:nagy/emacs-openstack-modes"))
          .packages.${pkgs.stdenv.hostPlatform.system}.default.override
            {
              emacs = self.emacs;
            };

        gitlab-modes =
          (flakes.emacs-gitlab-modes or (builtins.getFlake "github:nagy/emacs-gitlab-modes"))
          .packages.${pkgs.stdenv.hostPlatform.system}.default.override
            {
              emacs = self.emacs;
            };

        network-modes =
          (flakes.emacs-network-modes or (builtins.getFlake "github:nagy/emacs-network-modes"))
          .packages.${pkgs.stdenv.hostPlatform.system}.default.override
            {
              emacs = self.emacs;
            };

        org-jxl-images =
          (flakes.org-jxl-images or (builtins.getFlake "github:nagy/org-jxl-images.el"))
          .packages.${pkgs.stdenv.hostPlatform.system}.org-jxl-images;

        yublin =
          (flakes.yublin or (builtins.getFlake "github:nagy/yublin.el"))
          .packages.${pkgs.stdenv.hostPlatform.system}.yublin;

        go-mod-ts-extras-mode =
          (flakes.go-mod-ts-extras-mode or (builtins.getFlake "github:nagy/go-mod-ts-extras-mode"))
          .packages.${pkgs.stdenv.hostPlatform.system}.go-mod-ts-extras-mode;

        gguf =
          (flakes.gguf or (builtins.getFlake "github:nagy/gguf.el"))
          .packages.${pkgs.stdenv.hostPlatform.system}.gguf;

        crate =
          (flakes.crate or (builtins.getFlake "github:nagy/crate.el"))
          .packages.${pkgs.stdenv.hostPlatform.system}.crate;

        derivation =
          (flakes.derivation or (builtins.getFlake "github:nagy/derivation.el"))
          .packages.${pkgs.stdenv.hostPlatform.system}.derivation;

        toml-ts-cargo-mode =
          (flakes.toml-ts-cargo-mode or (builtins.getFlake "github:nagy/toml-ts-cargo-mode"))
          .packages.${pkgs.stdenv.hostPlatform.system}.toml-ts-cargo-mode;

        ron-ts-mode =
          (flakes.emacs-ron-ts-mode or (builtins.getFlake "github:nagy/emacs-ron-ts-mode"))
          .packages.${pkgs.stdenv.hostPlatform.system}.ron-ts-mode;

        map-extras =
          (flakes.emacs-map-extras or (builtins.getFlake "github:nagy/emacs-map-extras"))
          .packages.${pkgs.stdenv.hostPlatform.system}.map-extras.override
            {
              emacs = self.emacs;
            };

        magit = super.magit.overrideAttrs (
          {
            postPatch ? "",
            ...
          }:
          {
            # needed for magit cherry spinout
            postPatch = postPatch + ''
              substituteInPlace lisp/magit-sequence.el \
                --replace-fail 'magit-perl-executable "perl"' 'magit-perl-executable "${lib.getExe pkgs.perl}"'
            '';
          }
        );

        sotlisp = super.sotlisp.overrideAttrs {
          src = pkgs.fetchFromGitHub {
            owner = "nagy";
            repo = "speed-of-thought-lisp";
            rev = "55eb75635490ec89c0903ccc21fd5c37fdb2a8d6";
            hash = "sha256-SZH4foUlazaJwlJAYGJNw2iTTvyQ6nrs1RhxppStILI=";
          };
          preferLocalBuild = true;
          allowSubstitutes = false;
        };

        ox-typst = super.ox-typst.overrideAttrs {
          src = pkgs.fetchFromGitHub {
            owner = "nagy";
            repo = "ox-typst";
            rev = "23b065ae230bc8e355c434b80ab37ffcffe72ef1";
            hash = "sha256-ikHc+KeIRbbooeol8sIm2Z3DlkREVNmtNVy5l3QmVOk=";
          };
          preferLocalBuild = true;
          allowSubstitutes = false;
        };

        magit-difftastic = repo.emacsPackages.magit-difftastic.override {
          magit = self.magit;
        };

        list-mode =
          (flakes.emacs-list-mode or (builtins.getFlake "github:nagy/emacs-list-mode"))
          .packages.${pkgs.stdenv.hostPlatform.system}.list-mode.override
            {
              emacs = self.emacs;
            };

        ctags-mode =
          (flakes.emacs-ctags-mode or (builtins.getFlake "github:nagy/emacs-ctags-mode"))
          .packages.${pkgs.stdenv.hostPlatform.system}.ctags-mode.overrideAttrs
            {
              packageRequires = [ self.magit-section ];
            };

        pictl =
          (
            (flakes.emacs-pictl or (builtins.getFlake "github:nagy/emacs-pictl"))
            .packages.${pkgs.stdenv.hostPlatform.system}.pictl.override
            {
              emacs = self.emacs;
            }
          ).overrideAttrs
            {
              packageRequires = [ self.list-mode ];
            };

        memoize = super.memoize.overrideAttrs {
          src = pkgs.fetchFromGitHub {
            owner = "nagy";
            repo = "emacs-memoize";
            rev = "985e95846b3442d0a9e87eeff2d8259ccaf0598f";
            hash = "sha256-EYq/3EPHvQSzdZ79eXONsyTcapr2CAQ6c14kHr5ug90=";
          };
          preferLocalBuild = true;
          allowSubstitutes = false;
        };

        hy-mode = super.hy-mode.overrideAttrs {
          src = pkgs.fetchFromGitHub {
            owner = "nagy";
            repo = "hy-mode";
            rev = "202b05423fe6b520c8c5d5cc1b87134bfd2c89b6";
            hash = "sha256-buDciWz8nbf0a8M2IPUZpbyQPHSugZCYDZqwSKIQqFY=";
          };
          preferLocalBuild = true;
          allowSubstitutes = false;
        };

        nix-mode = super.nix-mode.overrideAttrs (
          {
            packageRequires ? [ ],
            ...
          }:
          {
            src = pkgs.fetchFromGitHub {
              owner = "nagy";
              repo = "nix-mode";
              rev = "511b48de3f2aad8d34d029c6fa2f5aa7acf52492";
              hash = "sha256-rUzBsIA5v7xzwBq6U2VCl4cu2aP14qA9tjc46KO9enc=";
            };
            packageRequires = packageRequires ++ [ super.dash ];
            preferLocalBuild = true;
            allowSubstitutes = false;
          }
        );

        nixos =
          (flakes.nixos-el or (builtins.getFlake "github:nagy/nixos.el"))
          .packages.${pkgs.stdenv.hostPlatform.system}.nixos.overrideAttrs
            {
              packageRequires = [
                self.magit-section
                self.nix-mode
              ];
            };

        naysayer-theme = super.naysayer-theme.overrideAttrs {
          # prevent warnings
          postPatch = ''
            substituteInPlace naysayer-theme.el \
              --replace-fail '--- The naysayer color theme' \
              '--- The naysayer color theme -*- lexical-binding: t; -*-'
          '';
          preferLocalBuild = true;
          allowSubstitutes = false;
        };

      }
      // (builtins.mapAttrs (_name: f: f self super) cfg.extraOverrides)
    )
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
        flakes.emacs-overlay or (builtins.fetchTarball {
          # updated 2026-11-30
          # to update: curl -s https://api.github.com/repos/nix-community/emacs-overlay/commits/master | head -2
          url = "https://github.com/nix-community/emacs-overlay/archive/e13c4a64f3fde141b3063e4a75ed8950c1c53745.tar.gz";
          # Pinned, so pure evaluation works when the flake input is absent.
          sha256 = "03cn3fsi6d8ma55ff6kp436cs4j3yrcr9950xbvp55i017592ln1";
        })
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
