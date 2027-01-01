{
  lib,
  stdenv,
  fetchFromGitHub,
  python3Packages,
  callPackage,
  nix-update-script,
}:
let
  mathicsCore = callPackage ../mathics-core/package.nix { };
  threejs = callPackage ../mathics-threejs-backend/package.nix { };
in
python3Packages.buildPythonApplication rec {
  pname = "Mathics3-Frontend-django";
  version = "10.0.0-unstable-2026-12-31";
  pyproject = true;

  # setuptools rejects Nix's "-unstable-" version suffix; use a PEP 440 local version.
  realVersion = builtins.replaceStrings [ "-unstable-" ] [ ".post0+unstable." ] version;

  src = fetchFromGitHub {
    owner = "Mathics3";
    repo = "Mathics3-Frontend-django";
    rev = "42b1a6b1bf2d6dad745b9840139a32aa30a9a209";
    hash = "sha256-4AGafLPzvtRyklD4QK0SpltvN2N/67pFRxsDXwajLRk=";
  };

  postPatch = ''
    substituteInPlace mathics_django/version.py --replace-fail "10.0.1.dev0" "${realVersion}"
  '';

  build-system = [ python3Packages.setuptools ];
  dependencies =
    with python3Packages;
    [
      mathicsCore
      mathicsCore.passthru.mathics3Scanner
      django
      pygments
      requests
    ]
    ++ lib.optionals stdenv.hostPlatform.isDarwin [ scikit-image ];
  postInstall = ''
    install -Dm644 ${threejs}/share/mathics-threejs-backend/build.js \
      "$out/${python3Packages.python.sitePackages}/mathics_django/web/media/js/mathics-threejs-backend/build.js"
  '';
  pythonImportsCheck = [ "mathics_django" ];

  passthru.updateScript = nix-update-script {
    extraArgs = [ "--version=branch" ];
  };

  meta = {
    description = "Django web frontend for Mathics3";
    homepage = "https://github.com/Mathics3/Mathics3-Frontend-django";
    license = lib.licenses.gpl3Plus;
    mainProgram = "Mathics3Server";
  };
}
