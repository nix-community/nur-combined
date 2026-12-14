{
  lib,
  buildPythonPackage,
  fetchFromGitHub,
  aiohttp,
  cryptography,
  hatchling,
}:

buildPythonPackage rec {
  pname = "connectlife";
  version = "0.15.0";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "oyvindwe";
    repo = "connectlife";
    rev = "v${version}";
    hash = "sha256-Lm8yILspmwYbawsT3ezwTLogF0fPuHSNPz70ca/9D2I=";
  };

  build-system = [
    hatchling
  ];

  dependencies = [
    aiohttp
    cryptography
  ];

  pythonImportsCheck = [
    "connectlife"
  ];

  meta = with lib; {
    description = "Python library for ConnectLife API";
    homepage = "https://github.com/oyvindwe/connectlife";
    license = licenses.gpl3Only;
    maintainers = with maintainers; [ ];
    mainProgram = "connectlife";
  };
}
