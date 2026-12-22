{
  lib,
  fetchFromGitHub,
  python3Packages,
  callPackage,
  nix-update-script,
}:
let
  mathicsCore = callPackage ../mathics-core/package.nix { };
  moduleBase = callPackage ../mathics3-module-base/package.nix { };
in
python3Packages.buildPythonPackage {
  pname = "Mathics3-Module-networkx";
  version = "10.0.0-unstable-2026-12-20";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "Mathics3";
    repo = "Mathics3-Module-networkx";
    rev = "9fedac631ca90bf1ae6ee31c8345caf6d545376e";
    hash = "sha256-p9fRcAyFXqKvfroHaxf7+YbV2aPH8tSe66aTbbJwbk4=";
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

  passthru.updateScript = nix-update-script {
    attrPath = "mathics3-module-networkx";
    extraArgs = [ "--version=branch" ];
  };

  meta = {
    description = "NetworkX graph module for Mathics3";
    homepage = "https://github.com/Mathics3/Mathics3-Module-networkx";
    license = lib.licenses.gpl3Plus;
  };
}
