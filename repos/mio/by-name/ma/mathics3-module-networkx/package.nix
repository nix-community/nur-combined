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
  version = "10.0.0-unstable-2026-12-26";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "Mathics3";
    repo = "Mathics3-Module-networkx";
    rev = "ed669f3d4eaa8a2351a1b8a766cb559de46eef33";
    hash = "sha256-QygAizaOzVJwdWPdLhx04n7x7kVAuOMYyoBQPFI5pD8=";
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
