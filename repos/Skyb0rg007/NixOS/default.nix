{
  pkgs ? import <nixpkgs> { config.allowUnfree = true; },
  lib ? pkgs.lib,
  nix-update ? pkgs.nix-update,
  ...
}:
let
  ourLib = import ./lib.nix { inherit lib; };

  # Same interface as nixpkgs' nix-update-script, but using `nix-update` above.
  nix-update-script =
    {
      attrPath ? null,
      extraArgs ? [ ],
    }:
    [ "${nix-update}/bin/nix-update" ] ++ extraArgs ++ lib.optionals (attrPath != null) [ attrPath ];

  nixosModules = import ./modules/nixos {
    inherit lib;
    packagesFor = _: packages;
  };
  nixosTests = import ./tests/all-tests.nix {
    inherit pkgs nixosModules packages;
  };

  pythonOverride =
    interp:
    interp.override {
      packageOverrides =
        pself: psuper:
        lib.filesystem.packagesFromDirectoryRecursive {
          callPackage = pself.callPackage;
          directory = ./pkgs/python-modules;
        }
        // lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin (darwinPythonFixes interp pself psuper);
    };

  # geos and microsoft-gsl fail their own tests with clang 23 on Darwin: geos
  # in unit-geom-Envelope, microsoft-gsl by building its tests with -Werror.
  # TODO: drop once fixed in nixpkgs.
  darwinPythonFixes =
    interp: pself: psuper:
    let
      skipCheck = drv: drv.overrideAttrs { doCheck = false; };
      microsoft-gsl = skipCheck pkgs.microsoft-gsl;
    in
    {
      shapely = psuper.shapely.override { geos = skipCheck pkgs.geos; };
      onnxruntime = psuper.onnxruntime.override {
        onnxruntime = pkgs.onnxruntime.override {
          inherit microsoft-gsl;
          python3Packages = pself;
          pythonSupport = true;
        };
      };
      # visidata otherwise brings in the stock shapely.
      frictionless = psuper.frictionless.override {
        visidata = pkgs.visidata.override { python3Packages = pself; };
      };
      sherpa-onnx = psuper.sherpa-onnx.override {
        sherpa-onnx = pkgs.sherpa-onnx.override {
          python3Packages = pself;
          pythonSupport = true;
          onnxruntime = pkgs.onnxruntime.override { inherit microsoft-gsl; };
        };
      };
    }
    # Only 3.13, since cache.nixos.org has the 3.14 build.
    // lib.optionalAttrs (interp.pythonVersion == "3.13") {
      openai = psuper.openai.overridePythonAttrs (prevAttrs: {
        disabledTests = prevAttrs.disabledTests ++ [
          # Times out on the CI runners
          "test_fractional_source_deadlines"
        ];
      });
    };

  python3 = pythonOverride pkgs.python3;
  python313 = pythonOverride pkgs.python313;
  python314 = pythonOverride pkgs.python314;
  python315 = pythonOverride pkgs.python315;

  # Full package sets
  python3PackagesFull = python314PackagesFull;
  python313PackagesFull = python313.pkgs;
  python314PackagesFull = python314.pkgs;
  python315PackagesFull = python315.pkgs;

  # Packages defined only in this project
  python3ModulePackages = python314ModulePackages;
  python313ModulePackages = lib.filesystem.packagesFromDirectoryRecursive {
    callPackage = python313.pkgs.callPackage;
    directory = ./pkgs/python-modules;
  };
  python314ModulePackages = lib.filesystem.packagesFromDirectoryRecursive {
    callPackage = python314.pkgs.callPackage;
    directory = ./pkgs/python-modules;
  };
  python315ModulePackages = lib.filesystem.packagesFromDirectoryRecursive {
    callPackage = python315.pkgs.callPackage;
    directory = ./pkgs/python-modules;
  };

  python3Packages = lib.recurseIntoAttrs python314ModulePackages;
  python313Packages = lib.recurseIntoAttrs python313ModulePackages;
  python314Packages = lib.recurseIntoAttrs python314ModulePackages;
  python315Packages = lib.recurseIntoAttrs python315ModulePackages;

  # mkOcamlPackages =
  #   base:
  #   let
  #     merged = base // localOcamlModules;
  #     localOcamlModules = lib.filesystem.packagesFromDirectoryRecursive {
  #       callPackage = lib.callPackageWith (pkgs // packages // merged // { inherit nixosTests; });
  #       directory = ./pkgs/ocaml-modules;
  #     };
  #   in
  #   merged;
  #
  # ocamlPackages = mkOcamlPackages pkgs.ocamlPackages;
  # ocamlNg = lib.mapAttrs (
  #   _: v: if builtins.isAttrs v && v ? buildDunePackage then mkOcamlPackages v else v
  # ) pkgs.ocaml-ng;

  tcl9PackagesFull = pkgs.tcl9Packages // tcl9ModulePackages;
  tcl9ModulePackages = lib.filesystem.packagesFromDirectoryRecursive {
    callPackage = lib.callPackageWith (pkgs // packages // tcl9PackagesFull // { inherit nixosTests; });
    directory = ./pkgs/tcl-modules;
  };
  tcl9Packages = lib.recurseIntoAttrs tcl9ModulePackages;

  packages =
    lib.filesystem.packagesFromDirectoryRecursive {
      callPackage = lib.callPackageWith (
        pkgs
        // packages
        // {
          inherit
            python3
            python313
            python314
            python315
            nixosTests
            nix-update-script
            # ocamlPackages
            ;
          python3Packages = python3PackagesFull;
          python313Packages = python313PackagesFull;
          python314Packages = python314PackagesFull;
          python315Packages = python315PackagesFull;
          tcl9Packages = tcl9PackagesFull;
          # "ocaml-ng" = ocamlNg;
          nixpkgs = pkgs;
          zizmor = pkgs.zizmor.overrideAttrs (prevAttrs: {
            nativeBuildInputs = (prevAttrs.nativeBuildInputs or [ ]) ++ [ pkgs.pkg-config ];
            buildInputs = (prevAttrs.buildInputs or [ ]) ++ [ pkgs.aws-lc ];
          });
        }
      );
      directory = ./pkgs/by-name;
    }
    // {
      inherit (packages.landlock-policy.passthru) landlockPolicyFromClosure;
      inherit (packages.bald.passthru) useBaldLinker;

      inherit
        tcl9Packages
        # ocamlPackages
        python3Packages
        python313Packages
        python314Packages
        python315Packages
        ;
      # "ocaml-ng" = ocamlNg;
    };
in
# cache.nixos.org has far fewer builds for the non-default Python versions
assert lib.assertMsg
  (python3PackagesFull.python.pythonVersion == pkgs.python3Packages.python.pythonVersion)
  "python3Packages uses Python ${python3PackagesFull.python.pythonVersion}, but nixpkgs defaults to ${pkgs.python3Packages.python.pythonVersion}; update python3Packages in default.nix";
{
  inherit nixosModules;
  lib = ourLib;
}
// packages
