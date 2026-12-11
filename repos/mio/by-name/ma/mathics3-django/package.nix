{
  lib,
  fetchFromGitHub,
  python3Packages,
  callPackage,
}:
let
  mathicsCore = callPackage ../mathics-core/package.nix { };
  threejs = callPackage ../mathics-threejs-backend/package.nix { };
in
python3Packages.buildPythonApplication {
  pname = "Mathics3-Frontend-django";
  version = "0-unstable-2026-11-29";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "Mathics3";
    repo = "Mathics3-Frontend-django";
    rev = "015eb4636a3918205888261fe188e1ca0bace5c5";
    hash = "sha256-9OXAdWlGXH5F1YsPT2w72WAmXjPlwqwFvVwDJxjZ3E8=";
  };

  build-system = [ python3Packages.setuptools ];
  dependencies = with python3Packages; [
    mathicsCore
    mathicsCore.passthru.mathics3Scanner
    django
    pygments
    requests
  ];
  postInstall = ''
    install -Dm644 ${threejs}/share/mathics-threejs-backend/build.js \
      "$out/${python3Packages.python.sitePackages}/mathics_django/web/media/js/mathics-threejs-backend/build.js"
  '';
  pythonImportsCheck = [ "mathics_django" ];

  meta = {
    description = "Django web frontend for Mathics3";
    homepage = "https://github.com/Mathics3/Mathics3-Frontend-django";
    license = lib.licenses.gpl3Plus;
    mainProgram = "Mathics3Server";
  };
}
