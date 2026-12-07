{
  fetchFromGitHub,
  lib,
  buildPythonPackage,
  # Dependencies
  unstableGitUpdater,
  poetry-core,
  tqdm,
}:
buildPythonPackage (finalAttrs: {
  pname = "tqdm-loggable";
  version = "0-unstable-2026-12-06";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "tradingstrategy-ai";
    repo = "tqdm-loggable";
    rev = "b08ebb79626898ac892a94002141a663fbbac976";
    hash = "sha256-79O2tAgwLyCVlaZx2oQbv9V3phSZJsQnnupp5yomyo8=";
  };
  __structuredAttrs = true;
  strictDeps = true;
  propagatedBuildInputs = [
    poetry-core
    tqdm
  ];

  pythonImportsCheck = [ "tqdm_loggable" ];

  passthru.updateScript = unstableGitUpdater {
    url = "https://github.com/tradingstrategy-ai/tqdm-loggable";
    hardcodeZeroVersion = true;
  };
  meta = {
    mainProgram = "manual-tests";
    description = "TQDM progress bar helpers for logging and other headless application";
    homepage = "https://pypi.org/project/tqdm-loggable/";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ xddxdd ];
  };
})
