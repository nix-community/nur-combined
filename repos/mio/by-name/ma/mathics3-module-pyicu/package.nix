{
  lib,
  fetchFromGitHub,
  python3Packages,
  callPackage,
}:
let
  mathicsCore = callPackage ../mathics-core/package.nix { };
  moduleBase = callPackage ../mathics3-module-base/package.nix { };
in
python3Packages.buildPythonPackage {
  pname = "Mathics3-Module-PyICU";
  version = "0-unstable-2026-04-20";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "Mathics3";
    repo = "Mathics3-Module-PyICU";
    rev = "c3e1db76bf8be848fd7694a802bf88491e07d135";
    hash = "sha256-Cjsza5qNRMRT4qH0YT6RsodhXwV+epAuJmiDo1NWFvY=";
  };

  build-system = with python3Packages; [
    setuptools
    mathicsCore
    moduleBase
    pyicu
  ];
  dependencies = with python3Packages; [
    mathicsCore
    moduleBase
    pyicu
  ];
  pythonImportsCheck = [ "pymathics.icu" ];

  meta = {
    description = "ICU locale and alphabet functions for Mathics3";
    homepage = "https://github.com/Mathics3/Mathics3-Module-PyICU";
    license = lib.licenses.gpl3Plus;
  };
}
