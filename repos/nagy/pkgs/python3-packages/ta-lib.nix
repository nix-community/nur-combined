{
  pkgs,
  lib,
  buildPythonPackage,
  fetchPypi,
  fetchurl,
  cmake,
  cython,
  numpy,
  setuptools,
}:

buildPythonPackage (finalAttrs: {
  pname = "ta-lib";
  version = "0.8.4";
  pyproject = true;
  # cmake here is only a binary setup.py shells out to for the bundled C
  # library; the project itself is built by setuptools.
  dontUseCmakeConfigure = true;

  src = fetchPypi {
    pname = "ta_lib";
    inherit (finalAttrs) version;
    hash = "sha256-knizXRhEMH6eiZJFZahxxhj2Jp6yqo6/abKb8z3FN28=";
  };

  # Since 0.8.3 a source build downloads and statically links the matching
  # TA-Lib C release; hand it the exact artifact offline instead.  The assert
  # says when nixpkgs' own ta-lib is new enough to drop this fallback.
  env.TA_LIB_SOURCE =
    assert lib.assertMsg (!lib.versionAtLeast pkgs.ta-lib.version finalAttrs.version)
      "nixpkgs ta-lib is ${pkgs.ta-lib.version}: drop the fetchurl fallback and set env.TA_LIB_SOURCE = pkgs.ta-lib.src";
    fetchurl {
      url = "https://github.com/TA-Lib/ta-lib/releases/download/v${finalAttrs.version}/ta-lib-${finalAttrs.version}-src.tar.gz";
      hash = "sha256-6Pj1ph5rCYHSMUSF1RUWYHNYKLpGH71+vO0dExLtyuM=";
    };

  build-system = [
    cmake
    cython
    numpy
    setuptools
  ];

  dependencies = [
    numpy
  ];

  pythonImportsCheck = [
    "talib"
  ];

  meta = {
    description = "Python wrapper for TA-Lib";
    homepage = "https://pypi.org/project/TA-Lib";
    license = lib.licenses.bsd2;
    maintainers = with lib.maintainers; [ nagy ];
  };
})
