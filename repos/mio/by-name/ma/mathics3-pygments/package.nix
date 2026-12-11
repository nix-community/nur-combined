{
  lib,
  fetchFromGitHub,
  python3Packages,
  callPackage,
}:
let
  mathicsCore = callPackage ../mathics-core/package.nix { };
in
python3Packages.buildPythonPackage {
  pname = "Mathics3_pygments";
  version = "0-unstable-2026-12-11";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "Mathics3";
    repo = "Mathics3-pygments";
    rev = "feae008d6b576edc9785dc2b2984bfba86236a85";
    hash = "sha256-zua8OMU4fKJX0axpB0NW+Y9AVz8bvO6j0z2Xx1exoCk=";
  };

  build-system = with python3Packages; [
    setuptools
    wheel
    pyyaml
    click
  ];
  dependencies = with python3Packages; [
    pygments
    mathicsCore.passthru.mathics3Scanner
    click
  ];
  pythonImportsCheck = [ "mathics_pygments" ];

  meta = {
    description = "Pygments lexer for Mathematica and Wolfram Language";
    homepage = "https://github.com/Mathics3/Mathics3-pygments";
    license = lib.licenses.mit;
  };
}
