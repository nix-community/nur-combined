{
  lib,
  stdenv,
  desktopToDarwinBundle,
  fetchpatch,
  graphviz,
  gsettings-desktop-schemas,
  gtk3,
  libredwg,
  nixpkgs_pkgs,
  qt6,
  which,
}:

# nixpkgs marks FreeCAD as Linux-only and unconditionally adds Qt Wayland. The
# upstream build supports macOS, but installs the GUI and command-line
# executables under $out/MacOS rather than $out/bin.
if !stdenv.hostPlatform.isDarwin then
  nixpkgs_pkgs.freecad
else
  let
    # Clang 23 breaks several dependencies of FreeCAD's VTK module:
    # - microsoft-gsl: the new lifetime-safety diagnostics are errors.
    # - hmat-oss: builds with -Werror and two counters that only exist in the
    #   glibc code path are unused.
    # - geos: its Envelope test expects FE_INVALID to be raised, and clang on
    #   aarch64-darwin does not set that flag. Upstream (3.15.1) only skips
    #   the check for optimized Clang on x86_64, so exclude that one test.
    # VTK builds its own GDAL through a package scope that re-supplies these
    # arguments, so override them in a package set instead of one package.
    pkgs = nixpkgs_pkgs.extend (
      _final: prev: {
        microsoft-gsl = prev.microsoft-gsl.overrideAttrs (old: {
          env = (old.env or { }) // {
            NIX_CFLAGS_COMPILE =
              (old.env.NIX_CFLAGS_COMPILE or "")
              + " -Wno-error=lifetime-safety-intra-tu-suggestions -Wno-error=lifetime-safety-intra-tu-constructor-suggestions";
          };
        });

        hmat-oss = prev.hmat-oss.overrideAttrs (old: {
          env = (old.env or { }) // {
            NIX_CFLAGS_COMPILE = (old.env.NIX_CFLAGS_COMPILE or "") + " -Wno-error=unused-but-set-global";
          };
        });

        geos = prev.geos.overrideAttrs (old: {
          cmakeFlags = (old.cmakeFlags or [ ]) ++ [
            "-DCMAKE_CTEST_ARGUMENTS=--exclude-regex;unit-geom-Envelope"
          ];
        });

        # gdal's reproject test crashes (signal 5) on aarch64-darwin.
        gdal = prev.gdal.overrideAttrs (old: {
          disabledTests = (old.disabledTests or [ ]) ++ [
            "test_gdalalg_raster_reproject_complete_output_crs"
          ];
        });
      }
    );

    pythonDeps = with pkgs.python3Packages; [
      boost
      gitpython
      matplotlib
      opencamlib
      pivy
      ply
      pybind11
      pycollada
      pyside6
      python
      pyyaml
      scipy
      shiboken6
      vtk
      networkx
    ];
  in
  pkgs.freecad.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [
      (fetchpatch {
        name = "freecad-techdraw-std-abs-libcxx.patch";
        url = "https://github.com/FreeCAD/FreeCAD/commit/9e5555fe3fd762474a531da72a3aa1a3cdb1b6c4.patch";
        hash = "sha256-l7MTe8yo3u3A2SS0Ndm952pUtQLYMwNgS55Yr54y7dI=";
      })
      ./libcxx-std-less.patch
    ];

    # FreeCAD's headers and the compatibility patch use CRLF line endings.
    patchFlags = [
      "-p1"
      "--binary"
    ];

    nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ desktopToDarwinBundle ];

    # Qt Wayland is Linux-only. ifcopenshell is optional and currently marked
    # broken on Darwin, so leave that BIM import extra out of this build.
    buildInputs = builtins.filter (
      input:
      !(builtins.elem (input.name or "") [
        qt6.qtwayland.name
        pkgs.python3Packages.ifcopenshell.name
      ])
    ) (old.buildInputs or [ ]);

    qtWrapperArgs = [
      "--set"
      "COIN_GL_NO_CURRENT_CONTEXT_CHECK"
      "1"

      "--prefix"
      "PATH"
      ":"
      (lib.makeBinPath [
        graphviz
        libredwg
        which
      ])

      "--prefix"
      "PYTHONPATH"
      ":"
      (pkgs.python3Packages.makePythonPath pythonDeps)

      "--prefix"
      "XDG_DATA_DIRS"
      ":"
      "${gsettings-desktop-schemas}/share/gsettings-schemas/${gsettings-desktop-schemas.name}:${gtk3}/share/gsettings-schemas/${gtk3.name}"
    ];

    postInstall = (old.postInstall or "") + ''
      mkdir -p $out/bin $out/share/applications \
        $out/share/icons/hicolor/scalable/apps

      ln -s ../MacOS/FreeCAD $out/bin/FreeCAD
      ln -s ../MacOS/FreeCADCmd $out/bin/FreeCADCmd

      # FreeCAD only installs these freedesktop files on non-Darwin platforms.
      install -Dm644 ${old.src}/src/XDGData/org.freecad.FreeCAD.desktop \
        $out/share/applications/org.freecad.FreeCAD.desktop
      install -Dm644 ${old.src}/src/Gui/Icons/freecad-icon-16.png \
        $out/share/icons/hicolor/16x16/apps/org.freecad.FreeCAD.png
      install -Dm644 ${old.src}/src/Gui/Icons/freecad-icon-32.png \
        $out/share/icons/hicolor/32x32/apps/org.freecad.FreeCAD.png
      install -Dm644 ${old.src}/src/Gui/Icons/freecad-icon-48.png \
        $out/share/icons/hicolor/48x48/apps/org.freecad.FreeCAD.png
      install -Dm644 ${old.src}/src/Gui/Icons/freecad-icon-64.png \
        $out/share/icons/hicolor/64x64/apps/org.freecad.FreeCAD.png
      install -Dm644 ${old.src}/src/Gui/Icons/freecad.svg \
        $out/share/icons/hicolor/scalable/apps/org.freecad.FreeCAD.svg
    '';

    # The upstream postFixup adds lowercase aliases that collide with the
    # uppercase executables on Darwin's case-insensitive filesystem.
    postFixup = ''
      mv $out/share/doc $out
      ln -s $out/doc $out/share/doc

      cp ${old.src}/src/MacAppBundle/FreeCAD.app/Contents/Resources/freecad.icns \
        $out/Applications/FreeCAD.app/Contents/Resources/org.freecad.FreeCAD.icns
    '';

    meta = (old.meta or { }) // {
      platforms = lib.platforms.darwin;
    };
  })
