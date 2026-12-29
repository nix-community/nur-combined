{
  config,
  lib,
  pkgs,
  ...
}:

let
  repo = import ../. { inherit pkgs; };
  # Minimal x86_64-linux build of NEO Emacs (Neomacs) v0.0.23.  The fork's
  # nix/package.nix minimal variant removes webview/WPE, video/GStreamer and
  # neo-term at compile time while keeping the Cranelift JIT, jemalloc allocator
  # and SQLite; its wrapper also forces NEOMACS_DISABLE_WPE=1 as a runtime guard.
  #
  # Pinned to nagy/neomacs main
  # (upstream main 4af8d9f9a4 plus XKB Hyper, IME commit modifiers, the
  # minimal build variant, mouse-autoselect-window,
  # set-window-configuration buffer-list-update-hook fix, and the GUI
  # tab-bar-height preservation fix), built against
  # nagy/neomacs-winit c4efd1985dec74408aa13e19726e87ea9d6594d7.
  # updated 2026-12-28
  neomacs =
    assert lib.assertMsg (
      pkgs.stdenv.hostPlatform.system == "x86_64-linux"
    ) "neomacs-custom-build supports x86_64-linux only";
    let
      upstream = builtins.getFlake "github:nagy/neomacs/fe0fb286b6ca0d3b1dcb119d95c19050ccc4ffa0";
      source = upstream.outPath;
      rustToolchain = pkgs.symlinkJoin {
        name = "rust-${pkgs.rustc.version}";
        paths = [
          pkgs.cargo
          pkgs.rustc
        ];
      };
      workspace = lib.importTOML "${source}/Cargo.toml";
    in
    import "${source}/nix/package.nix" {
      inherit pkgs rustToolchain source;
      crane = upstream.inputs.crane;
      version = workspace.workspace.package.version;
      wpeWebkit = null;
      minimal = true;
    };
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
