{ lib, python, buildPythonPackage, fetchPypi }:

buildPythonPackage rec {
    pname = "pmlb";
    version = "1.0.1.post3";

    src = fetchPypi {
      inherit pname version;

      sha256 = "sha256-/xGVq/C1Ty4G6o8wyVp0bmVhxdXgHvg5UBWMt/9YoxU=";
    };

    buildInputs = with python.pkgs; [ pandas requests pyyaml scikit-learn ];

    doCheck = false;

    pyproject = true;
    build-system = with python.pkgs; [ setuptools ];

    meta = with lib; {
      homepage = "https://github.com/EpistasisLab/penn-ml-benchmarks";
      description = "A Python wrapper for the Penn Machine Learning Benchmark data repository.";
      license = licenses.mit;
    };
}
