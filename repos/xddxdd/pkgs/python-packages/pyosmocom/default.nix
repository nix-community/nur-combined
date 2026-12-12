{
  fetchgit,
  lib,
  buildPythonPackage,
  # Dependencies
  unstableGitUpdater,
  setuptools,
  construct,
  gsm0338,
}:
buildPythonPackage (finalAttrs: {
  pname = "pyosmocom";
  version = "0.0.12-unstable-2026-12-11";
  pyproject = true;

  src = fetchgit {
    url = "https://gitea.osmocom.org/osmocom/pyosmocom.git";
    rev = "5c7dad27627ac454477e3b92fcaf30e2a8925613";
    fetchSubmodules = false;
    hash = "sha256-MLpognrqMil/L0kuUy0Fv5/3g4GALVL3tVXpCv3cW4Q=";
  };
  build-system = [ setuptools ];
  dependencies = [
    construct
    gsm0338
  ];

  pythonImportsCheck = [ "osmocom" ];

  passthru.updateScript = unstableGitUpdater {
    url = "https://gitea.osmocom.org/osmocom/pyosmocom.git";
  };
  meta = {
    maintainers = with lib.maintainers; [ xddxdd ];
    description = "Python implementation of key Osmocom protocols/interfaces";
    homepage = "https://gitea.osmocom.org/osmocom/pyosmocom";
    license = with lib.licenses; [ gpl2Only ];
  };
})
