{
  fetchFromGitHub,
  lib,
  buildPythonPackage,
  # Dependencies
  aiohttp,
  aiohttp-retry,
  backoff,
  boto3,
  certifi,
  click,
  colorama,
  cryptography,
  fastapi,
  filelock,
  inquirerpy,
  nix-update-script,
  opentelemetry-api,
  packaging,
  paramiko,
  pathspec,
  prettytable,
  psutil,
  py-cpuinfo,
  pynacl,
  requests,
  rich,
  setuptools,
  setuptools-scm,
  tomli,
  tomlkit,
  tqdm-loggable,
  urllib3,
  uvicorn,
  watchdog,
}:

buildPythonPackage (finalAttrs: {
  pname = "runpod";
  version = "2.5.0";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "runpod";
    repo = "runpod-python";
    tag = "v${finalAttrs.version}";
    hash = "sha256-0fiwjSv3x+4AtL8525gC/Q2dvygi3W+/0EeDLAUibT0=";
  };
  prePatch = ''
    cat requirements.txt | cut -d' ' -f1 > requirements2.txt
    mv requirements2.txt requirements.txt
  '';

  propagatedBuildInputs = [
    aiohttp
    aiohttp-retry
    backoff
    boto3
    certifi
    click
    colorama
    cryptography
    fastapi
    filelock
    inquirerpy
    opentelemetry-api
    packaging
    paramiko
    pathspec
    prettytable
    psutil
    py-cpuinfo
    pynacl
    requests
    rich
    setuptools
    setuptools-scm
    tomli
    tomlkit
    tqdm-loggable
    urllib3
    uvicorn
    watchdog
  ];

  pythonImportsCheck = [ "runpod" ];

  passthru.updateScript = nix-update-script { };
  meta = {
    changelog = "https://github.com/runpod/runpod-python/releases/tag/v${finalAttrs.version}";
    description = "Python library for RunPod API and serverless worker SDK";
    homepage = "https://github.com/runpod/runpod-python";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ xddxdd ];
    mainProgram = "runpod";
  };
})
