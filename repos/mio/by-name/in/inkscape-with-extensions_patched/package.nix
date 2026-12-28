{
  lib,
  pkgs,
  stdenv,
  inkscapeExtensions ? null,
  ...
}:

# nixpkgs' inkscape-with-extensions fails when extensions are selected (and
# defaults to no extensions at all). This variant defaults to all available
# extensions and carries the fixes needed to build them with the current
# nixpkgs Python metadata checks and Darwin Clang:
#  - qreactor: the PyPI metadata name is qt-reactor, not qreactor-unstable.
#  - inkcut: upstream pyproject.toml still says 2.2.0 while the source tag is
#    2.1.8, so the metadata version check fails.
#  - pyqtgraph: its Qt tests segfault on Darwin headless builders.
#  - geos: unit-geom-Envelope fails its test on Darwin; shapely depends on it.
#  - gtksourceview3: Clang rejects a pointer type mismatch in gtksourceview.c;
#    textext imports gtk3/gtksourceview3.
#  - textext: setup.py runs `inkscape --version`, which needs display access;
#    it also ships no PyPI metadata matching the derivation name.
#  - silhouette: missing python libusb1 dependency, and its udev/umockdev tests
#    are Linux-only; its metadata name also differs from the derivation name.
let
  isDarwin = stdenv.hostPlatform.isDarwin;
  isLinux = stdenv.hostPlatform.isLinux;

  patchedPkgs = pkgs.extend (
    final: prev: {
      geos = prev.geos.overrideAttrs (old: lib.optionalAttrs isDarwin { doCheck = false; });

      gtksourceview3 = prev.gtksourceview3.overrideAttrs (old: {
        env = (old.env or { }) // {
          NIX_CFLAGS_COMPILE =
            (old.env.NIX_CFLAGS_COMPILE or "")
            + lib.optionalString stdenv.cc.isClang " -Wno-error=incompatible-pointer-types";
        };
      });

      python3 = prev.python3.override {
        packageOverrides = pself: psuper: {
          qreactor = psuper.qreactor.overrideAttrs (old: {
            dontCheckPythonMetadata = true;
          });
          pyqtgraph = psuper.pyqtgraph.overrideAttrs (
            old:
            lib.optionalAttrs isDarwin {
              doCheck = false;
              doInstallCheck = false;
            }
          );
          shapely = psuper.shapely.override { geos = final.geos; };
        };
      };

      inkcut = (prev.inkcut.override { python3 = final.python3; }).overrideAttrs (old: {
        dontCheckPythonMetadata = true;
      });
    }
  );

  silhouette = patchedPkgs.inkscape-extensions.silhouette.overrideAttrs (old: {
    propagatedBuildInputs = (old.propagatedBuildInputs or [ ]) ++ [ patchedPkgs.python3.pkgs.libusb1 ];
    dontCheckPythonMetadata = true;
    doCheck = isLinux;
    doInstallCheck = isLinux;
    nativeCheckInputs = lib.optionals isLinux (old.nativeCheckInputs or [ ]);
  });

  textext = patchedPkgs.inkscape-extensions.textext.overrideAttrs (
    old:
    {
      dontCheckPythonMetadata = true;
    }
    // lib.optionalAttrs isDarwin {
      __noChroot = true;
    }
  );

  patchedExtensions = patchedPkgs.inkscape-extensions // {
    inherit silhouette textext;
  };

  allExtensions = lib.filter (
    pkg:
    lib.isDerivation pkg && !(pkg.meta.broken or false) && lib.meta.availableOn stdenv.hostPlatform pkg
  ) (builtins.attrValues patchedExtensions);

  selectedExtensions = if inkscapeExtensions == null then allExtensions else inkscapeExtensions;
in
patchedPkgs.inkscape-with-extensions.override {
  inkscape = pkgs.inkscape;
  inkscapeExtensions = selectedExtensions;
}
