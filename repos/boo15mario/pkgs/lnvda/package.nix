{
  lib,
  callPackage,
  fetchFromGitHub,
  stdenv,
  python313,
  icu,
  liblouis,
  pkgsCross,
  wineWow64Packages,
  wxwidgets_3_3,
}:

# LNVDA (Linda): NVDA, the screen reader, on Linux.
# Upstream (getlinda/linda) distributes primarily through Nix — its
# repo ships flake.nix and a nix/ directory — so this package is a
# thin wrapper over upstream's own Nix expressions: it pins upstream
# main and assembles the reader exactly as upstream's flake does.
# The nix/*.nix expressions are vendored copies in ./nix (with the
# packaging/mathcat files one of them reads in ./packaging), not
# imports from inside the pinned source: this repo's CI evaluates
# every package under restricted evaluation, which forbids
# realising or reading the fetched source tree during evaluation,
# and upstream's expressions import, readFile and fileset their own
# checkout at evaluation time. The pinned source is therefore used
# only as a build-time input, handed to the vendored linda.nix and
# wine.nix as their lindaSrc argument; the few evaluation-time
# touches of the tree are adapted and marked in the vendored files.
# What is assembled (the Python 3.13
# package set with nix/python-packages.nix overrides: brlapi,
# configobj, louis, fast-diff-match-patch, fuzzysearch, l2m4m,
# markdown-link-attr-modifier, mdx-gh-links; NVDA's pinned eSpeak NG
# fork; the CLDR data; MathCATForC; the openevv speech driver; the
# native libraries — virtual-buffer storage/renderer, PipeWire sink,
# and the linda-keyd key capture helper; and the cross-compiled Wine
# bridge). The reader is not version-released upstream (the only
# GitHub release is the linda-keyd packages), so the pin is a main
# commit: ca81ee54b4737e2980b9e3a72fbac009a71bd1a2 (Dec 29, 2026),
# based on NVDA 2026.3.1 — the same source line as the Dec 2026
# OBS/COPR distro packages (linda / linda-python / mathcat-for-c),
# advanced to upstream's current main at Alek's direction. The
# program is `linda` ($out/bin/linda).
#
# Divergences from upstream's flake, all forced by this repo's /
# nix-config's nixpkgs pin (which is older than upstream's pin):
# python-xlib is now `xlib`; wxPython 4.3.2 and liblouis 3.39.0 are
# built locally (see pythonWith and liblouis339 below) because the
# pin carries only wxPython 4.2 and liblouis 3.33.
#
# The upstream package's own checks run with the build: Meson's
# engine suite for the libraries and files suite for the program,
# plus linda.nix's install check (installPaths values, library
# presence, launcher environment hygiene, documentation pages).
let
  src = fetchFromGitHub {
    owner = "getlinda";
    repo = "linda";
    rev = "ca81ee54b4737e2980b9e3a72fbac009a71bd1a2";
    hash = "sha256-BQuQ5PVA/LXR7nv0dkc8M0UFgnNsbTO2BmADz4+N9ZA=";
  };

  # openevv's source, for its engine library and its NVDA driver, by
  # revision so that a build anywhere compiles the same engine (the
  # same pin upstream's flake uses).
  openevvSrc = fetchFromGitHub {
    owner = "Mudb0y";
    repo = "openevv";
    rev = "7ffd7549e985a46ac1dcb0264c95b9111cbde304";
    hash = "sha256-Ux/dUiysTt8OeXU+aNGg4UFjBAnWEqsA0EPZUomgHnI=";
  };

  # NVDA pins Python 3.13. Staying on it keeps the imported code, and
  # the add-ons written against it, on the interpreter they were
  # tested with rather than on whatever python3 currently is.
  # liblouis 3.39.0: the LNVDA flake's pin carries it, this pin
  # carries 3.33.0, whose source tree predates the pyproject layout
  # LNVDA's louis binding package (nix/louis.nix) builds from, and
  # whose C library the 3.39 binding cannot assume. Same nixpkgs
  # expression, version and source moved to 3.39.0; used for the
  # binding, the C library and the tables alike.
  liblouis339 = liblouis.overrideAttrs (old: {
    version = "3.39.0";
    src = fetchFromGitHub {
      owner = "liblouis";
      repo = "liblouis";
      rev = "v3.39.0";
      hash = "sha256-ovDQ8wGOr2vw87DcVCI/RqA7jbZOhFB6Uc9IM2IKPDk=";
    };
    # 3.39 installs its documentation where some pins' expressions
    # do not gather it, leaving the declared doc output empty
    # (which fails the build); dropping the output instead breaks
    # other pins, whose install rules address $doc directly. Keep
    # the outputs and put a marker in doc when nothing landed
    # there, so both shapes of the expression build.
    postInstall = (old.postInstall or "") + ''
      if [ -n "''${doc:-}" ] && [ -z "$(ls -A "$doc" 2>/dev/null)" ]; then
        mkdir -p "$doc/share/doc/liblouis"
        touch "$doc/share/doc/liblouis/.empty"
      fi
    '';
  });

  # wxWidgets 3.3.4: this pin's wxwidgets_3_3 is 3.3.1, whose
  # wxDisplay has no GetRawPPI — wxPython 4.3.2's generated bindings
  # call it and fail to compile. The LNVDA flake's pin carries
  # 3.3.4. Same nixpkgs expression (no version-specific patches),
  # version and source moved.
  wxwidgets334 = wxwidgets_3_3.overrideAttrs (old: {
    version = "3.3.4";
    src = fetchFromGitHub {
      owner = "wxWidgets";
      repo = "wxWidgets";
      tag = "v3.3.4";
      fetchSubmodules = true;
      hash = "sha256-J04XE/62Ih+ZnYkl3cMEAAKRnFhPmOynMbZUbozk/gY=";
    };
  });

  pythonWith =
    base:
    let
      interpreter = base.override {
        self = interpreter;
        packageOverrides =
          self: super:
          (import ./nix/python-packages.nix self super)
          // {
            # LNVDA's louis binding, but against liblouis 3.39 (above).
            louis = self.callPackage ./nix/louis.nix { liblouis = liblouis339; };
          }
          // {
            # wxPython 4.3.2, which the LNVDA flake gets from its
            # nixpkgs pin's wxpython_4_3: this repo's and nix-config's
            # pins carry only wxPython 4.2 (as `wxpython`), whose GTK
            # list controls reach AT-SPI as empty panels (see the
            # pythonPackages comment below). The expression is
            # nixpkgs' wxpython/4.3.nix (pin
            # d4f25a3e562008648d45bcf2d70bcc7422cad84e), built here
            # against wxWidgets 3.3.4 (wxwidgets334, above); its
            # one patch file is fetched from the same pin.
            wxpython_4_3 = self.callPackage (
              {
                lib,
                stdenv,
                buildPythonPackage,
                setuptools,
                fetchPypi,
                replaceVars,
                fetchurl,
                autoPatchelfHook,
                cython,
                pkg-config,
                python,
                which,
                cairo,
                gst_all_1,
                gtk3,
                libGL,
                libGLU,
                libsm,
                libxinerama,
                libxtst,
                libxxf86vm,
                libglvnd,
                libgbm,
                pango,
                webkitgtk_4_1,
                wxwidgets_3_3,
                xorgproto,
                numpy,
                pillow,
                six,
              }:
              buildPythonPackage (finalAttrs: {
                pname = "wxpython";
                version = "4.3.2";
                pyproject = false;

                src = fetchPypi {
                  inherit (finalAttrs) pname version;
                  hash = "sha256-VTG6qTREiKFQgaay6utnrwR9EqgUz2V8CCNgzMNyBPs=";
                };

                patches = [
                  (replaceVars
                    (fetchurl {
                      url = "https://raw.githubusercontent.com/NixOS/nixpkgs/d4f25a3e562008648d45bcf2d70bcc7422cad84e/pkgs/development/python-modules/wxpython/4.2-ctypes.patch";
                      hash = "sha256-cUkrcKG52Eo0ufmxhCiN9WXBCW+R/MNrCR7vqVFk8TY=";
                    })
                    {
                      libgdk = "${lib.getLib gtk3}/lib/libgdk-3${stdenv.hostPlatform.extensions.sharedLibrary}";
                      libpangocairo = "${lib.getLib pango}/lib/libpangocairo-1.0${stdenv.hostPlatform.extensions.sharedLibrary}";
                      libcairo = "${lib.getLib cairo}/lib/libcairo${stdenv.hostPlatform.extensions.sharedLibrary}";
                    }
                  )
                ];

                nativeBuildInputs = [
                  cython
                  pkg-config
                  setuptools
                  which
                  wxwidgets_3_3
                ]
                ++ lib.optionals stdenv.hostPlatform.isLinux [ autoPatchelfHook ];

                buildInputs = [
                  wxwidgets_3_3
                ]
                ++ lib.optionals stdenv.hostPlatform.isLinux [
                  gst_all_1.gst-plugins-base
                  gst_all_1.gstreamer
                  libGL
                  libGLU
                  libsm
                  libxinerama
                  libxtst
                  libxxf86vm
                  libglvnd
                  libgbm
                  webkitgtk_4_1
                  xorgproto
                ];

                propagatedBuildInputs = [
                  numpy
                  pillow
                  six
                ];

                buildPhase = ''
                  runHook preBuild

                  export PATH="${wxwidgets_3_3}/bin:$PATH"

                  ${python.pythonOnBuildForHost.interpreter} build.py -v --use_syswx build_py

                  runHook postBuild
                '';

                installPhase = ''
                  runHook preInstall

                  ${python.pythonOnBuildForHost.interpreter} setup.py install --skip-build --prefix=$out
                  wrapPythonPrograms

                  runHook postInstall
                '';

                # The majority of the tests require a graphical environment.
                doCheck = false;

                pythonImportsCheck = [ "wx" ];

                meta = {
                  description = "Cross platform GUI toolkit for Python, Phoenix version";
                  homepage = "http://wxpython.org/";
                  license = with lib.licenses; [
                    lgpl2Plus
                    wxWindowsException31
                  ];
                };
              })
            ) { wxwidgets_3_3 = wxwidgets334; };
          };
      };
    in
    interpreter;
  pythonInterpreter = pythonWith python313;

  # wxPython is 4.3 where this NVDA release pins 4.2: under 4.2 on
  # GTK a list control reaches AT-SPI as an empty panel, so its items
  # cannot be read at all. (List verbatim from the LNVDA flake.)
  pythonPackages =
    ps: with ps; [
      bleak
      # The BRLTTY driver's client; BRLTTY itself is the system's.
      brlapi
      configobj
      cryptography
      dbus-fast
      detect-secrets
      diff-match-patch
      fast-diff-match-patch
      fuzzysearch
      l2m4m
      louis
      lxml
      markdown
      markdown-link-attr-modifier
      mdx-gh-links
      mdx-truly-sane-lists
      nh3
      parameterized
      psutil
      pygobject3
      pymdown-extensions
      pyphen
      pyqt6
      pyserial
      pytest
      # The X key source. The LNVDA flake's pin still calls it
      # python-xlib; this pin renamed the attribute to xlib.
      xlib
      pywayland
      regex
      requests
      schedule
      unittest-xml-reporting
      url-normalize
      wxpython_4_3
      xkbcommon
    ];
  python = pythonInterpreter.withPackages pythonPackages;

  louisTables = "${liblouis339}/share/liblouis/tables";
  nvdaCldr = callPackage ./nix/nvda-cldr.nix { };
  mathcatForC = callPackage ./nix/mathcat-for-c.nix { };
  espeak = callPackage ./nix/espeak-ng.nix { };

  # What git describe says of the locked openevv revision, which a
  # flake input does not record (value from the LNVDA flake).
  openevvVersion = "0.7-0-g7ffd754";
  openevvLibeci = callPackage ./nix/openevv-libeci.nix {
    src = openevvSrc;
    version = openevvVersion;
  };
  openevvDriver = callPackage ./nix/openevv-driver.nix {
    src = openevvSrc;
    version = openevvVersion;
    libeci = openevvLibeci;
  };

  # The LINDA_ variables naming the native libraries and data Linux
  # code loads, which the package's Meson build fixes in
  # linuxPlatform/installPaths.py (verbatim from the LNVDA flake).
  runtimeEnv = {
    LINDA_ICU_LIB_DIR = "${lib.getLib icu}/lib";
    # ICU exports every C symbol with this suffix, as in ubrk_open_78.
    LINDA_ICU_VERSION_MAJOR = lib.versions.major icu.version;
    LINDA_MATHCAT_LIB = "${mathcatForC}/lib/libmathcat_c.so.${mathcatForC.version}";
    LINDA_MATHCAT_DIR = "${mathcatForC}/share/mathcat";
    LINDA_ESPEAK_LIB = "${espeak}/lib/libespeak-ng.so.1";
    LINDA_ESPEAK_DATA_DIR = "${espeak}/share/espeak-ng-data";
    # linuxPlatform.synthDriverPaths puts it on NVDA's driver search path.
    LINDA_OPENEVV_DRIVER_DIR = "${openevvDriver}";
  };

  # Cross-compiled Wine PE bridge and NVDA Controller Client binaries
  # (x86_64 only, as in the LNVDA flake).
  wineBridge =
    if stdenv.hostPlatform.isx86_64 then
      callPackage ./nix/wine.nix {
        lindaSrc = src;
        mingw64Cc = pkgsCross.mingw-msvcrt-x86_64.stdenv.cc;
        mingw32Cc = pkgsCross.mingw-msvcrt-i686.stdenv.cc;
        mingw64McfgLib = "${lib.getLib pkgsCross.mingw-msvcrt-x86_64.windows.mcfgthreads}/lib";
        mingw32McfgLib = "${lib.getLib pkgsCross.mingw-msvcrt-i686.windows.mcfgthreads}/lib";
        mingw64McfgInc = "${lib.getDev pkgsCross.mingw-msvcrt-x86_64.windows.mcfgthreads}/include";
        mingw32McfgInc = "${lib.getDev pkgsCross.mingw-msvcrt-i686.windows.mcfgthreads}/include";
        wine = wineWow64Packages.stable;
      }
    else
      null;

  # The Meson build's two shapes. The libraries — browse mode's
  # storage and renderer and the PipeWire sink, with the key capture
  # helper — are a package of their own; the program installs them
  # from it, so that a change to the Python tree rebuilds neither.
  libraries = callPackage ./nix/linda.nix {
    lindaSrc = src;
    python = pythonInterpreter.withPackages pythonPackages;
    librariesOnly = true;
    keydService = true;
  };
in
(callPackage ./nix/linda.nix {
  lindaSrc = src;
  inherit
    python
    runtimeEnv
    louisTables
    nvdaCldr
    espeak
    libraries
    wineBridge
    openevvDriver
    ;
  liblouis = liblouis339;
  # callPackage would otherwise supply pkgs.tesseract and all its
  # language data. The default package looks for the system's
  # tesseract on PATH (as upstream's flake).
  tesseract = null;
}).overrideAttrs
  (old: {
    passthru = old.passthru // {
      # The libraries build (keyd_service on): the linda-keyd NixOS
      # module in modules/linda-keyd.nix runs its helper from here.
      inherit libraries;
    };
  })
