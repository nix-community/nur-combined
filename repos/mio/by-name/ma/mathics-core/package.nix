{
  lib,
  fetchFromGitHub,
  python3Packages,
  fetchPypi,
}:
let
  inherit (python3Packages) buildPythonPackage;
  scannerBuildPython = python3Packages.python.withPackages (ps: [
    ps.click
    ps.pyyaml
  ]);
  timedThreads = buildPythonPackage {
    pname = "timed-threads";
    version = "2.0.0";
    pyproject = true;
    build-system = with python3Packages; [
      setuptools
      wheel
    ];
    src = fetchPypi {
      pname = "timed_threads";
      version = "2.0.0";
      hash = "sha256-VdMOy1C7xUFoDttzTURM0jPtjKDk+JTuQEe2wXhu4ww=";
    };
  };
  scanner = buildPythonPackage {
    pname = "Mathics3_Scanner";
    version = "10.0.2.dev0";
    pyproject = true;
    src = fetchFromGitHub {
      owner = "Mathics3";
      repo = "Mathics3-scanner";
      rev = "2bb81cc7cc6a032741a6a615713ae9af9c47e2ce";
      hash = "sha256-rJD6QHqi4c1nsFUDDWxnrI3JR27YRoydnnsr/NUPqBg=";
    };
    postInstall = ''
      scannerData="$out/${python3Packages.python.sitePackages}/mathics_scanner/data"
      export PYTHONPATH="$out/${python3Packages.python.sitePackages}"
      ${scannerBuildPython}/bin/python mathics_scanner/generate/boxing_characters.py -o "$scannerData/boxing-characters.json"
      ${scannerBuildPython}/bin/python mathics_scanner/generate/named_characters.py -o "$scannerData/named-characters.json"
      ${scannerBuildPython}/bin/python mathics_scanner/generate/operators.py -o "$scannerData/operators.json"
    '';
    build-system = with python3Packages; [
      setuptools
      pyyaml
      click
    ];
    dependencies = with python3Packages; [
      pyyaml
      chardet_5
      click
    ];
    pythonImportsCheck = [ "mathics_scanner" ];
    meta = {
      description = "Tokenizer and character tables for the Wolfram Language";
      homepage = "https://github.com/Mathics3/Mathics3-scanner";
      license = lib.licenses.gpl3Plus;
    };
  };
in
buildPythonPackage rec {
  pname = "Mathics3";
  version = "10.0.2.dev0";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "Mathics3";
    repo = "mathics-core";
    rev = "43fd9bd70c1c884c2d21b9dd61e256b31d79f4fc";
    hash = "sha256-AiX/EctRtKZjrLkqY1z1sUazL5MdbcyPFnFSqBppI3k=";
  };

  postPatch = ''
    substituteInPlace mathics/version.py --replace-fail "10.0.2dev0" "${version}"
  '';

  build-system = with python3Packages; [
    setuptools
    wheel
    cython
    scanner
    packaging
  ];

  dependencies = with python3Packages; [
    scanner
    mpmath
    numpy
    palettable
    packaging
    pillow
    pint
    python-dateutil
    python-magic
    pympler
    requests
    scipy
    setuptools
    timedThreads
    sympy
  ];

  pythonImportsCheck = [ "mathics" ];

  passthru.mathics3Scanner = scanner;

  meta = {
    description = "An open-source Mathematica compatible computer algebra system";
    homepage = "https://mathics.org/";
    license = lib.licenses.gpl3Plus;
    mainProgram = "mathics";
  };
}
