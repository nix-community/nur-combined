{ lib
, python3
, fetchFromGitHub
, buildEnv
, makeBinaryWrapper
, git
, gcc
, stdenv
, stdenvNoCC
  # Version and upstream source are supplied by ./source.nix, which is exposed as
  # `kalico-src` for nix-update to bump (it follows the `src` attribute of the
  # attribute it is given, so it cannot see through the prepared tree below).
, version
, src
}:

let
  py = python3;
  sp = py.sitePackages;

  # Kalico's firmware build expects src/extras/{Kconfig,Makefile} to already
  # exist. It normally generates them by running scripts/find-firmware-extras.sh
  # through a /bin/bash shebang, which does not work on NixOS and cannot write
  # to the read-only store source that klipper-genconf builds from. Generate
  # them once here and drop the make-time hook.
  preparedSrc = stdenvNoCC.mkDerivation {
    pname = "kalico-source";
    inherit version src;

    dontConfigure = true;
    dontBuild = true;

    installPhase = ''
      runHook preInstall
      cp -a . $out
      chmod -R u+w $out
      cd $out
      bash scripts/find-firmware-extras.sh
      sed -i '/find-firmware-extras\.sh/d' Makefile
      runHook postInstall
    '';
  };

  # Load plugins
  plugins = import ./plugins {
    inherit lib stdenv python3 fetchFromGitHub git;
  };

  finalPackage = py.pkgs.buildPythonApplication (finalAttrs: {
    pname = "kalico";
    inherit version;
    src = preparedSrc;

    format = "pyproject";

    nativeBuildInputs = [
      py.pkgs.setuptools
      gcc
    ];

    postPatch = ''
            # Upstream's release tags use the YYYY.MM.NN scheme while
            # pyproject.toml still carries the old 0.x version, which makes
            # pythonMetadataCheckPhase reject the installed metadata.
            sed -i 's/^version = .*/version = "${version}"/' pyproject.toml

            # Remove version pinning from pyproject.toml to use nixpkgs versions
            sed -i 's/"cffi==\([^"]*\)"/"cffi"/' pyproject.toml
            sed -i 's/"greenlet==\([^"]*\)"/"greenlet"/' pyproject.toml
            sed -i 's/"markupsafe==\([^"]*\)"/"markupsafe"/' pyproject.toml
            sed -i 's/"numpy~=\([^"]*\)"/"numpy"/' pyproject.toml
            sed -i 's/"pyserial==\([^"]*\)"/"pyserial"/' pyproject.toml
            sed -i 's/"python-can~=\([^"]*\)"/"python-can"/' pyproject.toml

            # Kalico keeps klippy/ at the repository root, which setuptools'
            # autodiscovery does not find, resulting in an (almost) empty wheel.
            cat >> pyproject.toml <<'TOML'

      [tool.setuptools.packages.find]
      where = ["."]
      include = ["klippy*"]

      # klippy loads these data files from its package directory at runtime
      # (e.g. temperature_sensors.cfg), so they must be part of the wheel.
      [tool.setuptools.package-data]
      "klippy.chelper" = ["*.c", "*.h"]
      "klippy.extras" = ["*.cfg"]
      "klippy.extras.display" = ["*.cfg"]
      TOML

            # Keep the prebuilt c_helper.so portable and reproducible instead of
            # tuning it to the machine that happens to build the package.
            sed -i 's/^NATIVE_FLAGS = .*/NATIVE_FLAGS = ""/' klippy/chelper/__init__.py
    '';

    # Core dependencies from pyproject.toml
    propagatedBuildInputs = with py.pkgs; [
      cffi
      greenlet
      jinja2
      markupsafe
      matplotlib
      numpy
      pyserial
      python-can
      setuptools
    ];

    # Disable version checks - Kalico pins specific versions but Nix provides different ones
    disabledCheckPhases = [ "pythonRuntimeDepsCheckPhase" ];

    doCheck = false;

    postInstall = ''
      # Kalico compiles its C helper lazily into its own package directory,
      # which is read-only in the Nix store. Prebuild it here.
      pushd $out/${sp}
      ${py.interpreter} -c "import klippy.chelper as c; c.get_ffi()"
      popd

      # Moonraker derives `klipper_path` from the parent directory of klippy
      # (see klippy/webhooks.py) and then expects `config` (example configs)
      # and `docs` to live directly below it, just like in a regular Klipper
      # checkout. Since klippy is installed into site-packages, these have to
      # be placed next to it there; otherwise Moonraker warns that the paths
      # supplied for (config_examples) and (docs) are invalid.
      cp -r ${preparedSrc}/config $out/${sp}/config
      cp -r ${preparedSrc}/docs $out/${sp}/docs

      # Kalico declares no console script, but services.klipper runs
      # $package/bin/klippy. Ship a plain script; the wrapPythonPrograms hook
      # in postFixup adds the dependency search paths to its interpreter.
      mkdir -p $out/bin
      cat > $out/bin/klippy <<'PYEOF'
      #!${py.interpreter}
      import sys

      from klippy.printer import main

      sys.exit(main())
      PYEOF
      chmod +x $out/bin/klippy
    '';

    passthru = {
      withPlugins = f: (import ./wrapper.nix {
        inherit lib buildEnv makeBinaryWrapper python3;
        kalico = finalAttrs.finalPackage;
        inherit plugins;
      }) f;

      inherit plugins;
    };

    meta = with lib; {
      description = "Kalico: Klipper, but Limitless - Community-maintained fork of Klipper 3D printer firmware";
      longDescription = ''
        Kalico is a community-maintained fork of the Klipper firmware with support for
        experimental features and dangerous options. It includes a flexible plugin system
        for extending functionality with custom modules.
      '';
      homepage = "https://kalico.gg/";
      documentation = "https://docs.kalico.gg/";
      license = licenses.gpl3Only;
      maintainers = [ ];
      platforms = platforms.linux;
      mainProgram = "klippy";
    };
  });
in
finalPackage
