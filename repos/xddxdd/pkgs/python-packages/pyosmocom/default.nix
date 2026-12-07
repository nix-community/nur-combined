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
  version = "0.0.12-unstable-2026-11-27";
  pyproject = true;

  src = fetchgit {
    url = "https://gitea.osmocom.org/osmocom/pyosmocom.git";
    rev = "2db5ebbeb60ea81eb76291455ff268e8de901529";
    fetchSubmodules = false;
    hash = "sha256-359TM4PP+gzgjoVPW6b9x0R4GIzQ/o92L8NGirh0wfg=";
  };
  __structuredAttrs = true;
  strictDeps = true;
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
