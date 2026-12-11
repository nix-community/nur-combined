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
  pname = "Mathics3-Module-networkx";
  version = "0-unstable-2026-04-20";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "Mathics3";
    repo = "Mathics3-Module-networkx";
    rev = "04e03d08e0fba077ebabe85a0d97a02459d883c9";
    hash = "sha256-5c7UF3xO5Y6Pn/8iz9XYMFsut4NDsWdH6U44g1cFQLY=";
  };

  # Upstream's explicit package list omits the eval subpackage imported at runtime.
  postPatch = ''
    sed -i '/"pymathics.graph",/a\    "pymathics.graph.eval",' pyproject.toml
  '';

  build-system = with python3Packages; [
    setuptools
    moduleBase
    networkx
    matplotlib
  ];
  dependencies = with python3Packages; [
    mathicsCore
    moduleBase
    mpmath
    networkx
    pydot
    matplotlib
    scipy
  ];
  pythonImportsCheck = [ "pymathics.graph" ];

  meta = {
    description = "NetworkX graph module for Mathics3";
    homepage = "https://github.com/Mathics3/Mathics3-Module-networkx";
    license = lib.licenses.gpl3Plus;
  };
}
