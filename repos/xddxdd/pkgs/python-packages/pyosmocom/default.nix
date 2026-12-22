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
  version = "0.0.12-unstable-2026-12-21";
  pyproject = true;

  src = fetchgit {
    url = "https://gitea.osmocom.org/osmocom/pyosmocom.git";
    rev = "bd6b1025feedeb5288b88c4471c9fa188a32082a";
    fetchSubmodules = false;
    hash = "sha256-Ev4lUBUxODVOmsUB/fzOcfAlA4xCVonefjkA24g7UYM=";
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
