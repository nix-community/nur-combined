{
  lib,
  python3Packages,
  fetchFromGitHub,
  vastai,
  openssh,
  gnutar,
  gzip,
  bash,
  coreutils,
}:
python3Packages.buildPythonApplication {
  pname = "shukka";
  version = "0.1.0-unstable-2026-10-30";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "lillycham";
    repo = "shukka";
    rev = "9157a013ddcfb3876698c5fed56e97a5f535abeb";
    hash = "sha256-0fUhQZu/CrJapCl4pTmm2nFJEvbThMHH26VkfaFwx/A=";
  };

  build-system = [ python3Packages.setuptools ];

  makeWrapperArgs = [
    "--prefix"
    "PATH"
    ":"
    (lib.makeBinPath [
      vastai
      openssh
      gnutar
      gzip
    ])
  ];

  nativeCheckInputs = [
    bash
    gnutar
    gzip
    coreutils
  ];

  checkPhase = ''
    runHook preCheck
    python -m unittest discover -s tests -v
    runHook postCheck
  '';

  meta = {
    description = "Run a Nix flake app on a rented Vast.ai GPU with one command";
    homepage = "https://github.com/lillycham/shukka";
    license = lib.licenses.mit;
    mainProgram = "shukka";
  };
}
