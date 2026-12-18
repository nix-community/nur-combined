{
  fetchFromGitHub,
  gitUpdater,
  lib,
  python3,
  stdenv,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "vicinity";
  version = "0.5.0";

  src = fetchFromGitHub {
    owner = "MinishLab";
    repo = "vicinity";
    tag = "v${finalAttrs.version}";
    hash = "sha256-SXRxPdu5rNnG9hy3OMkL8biQEJNyFqy0ivP7AvJYblw=";
  };

  nativeBuildInputs = [
    python3.pkgs.pypaBuildHook
    python3.pkgs.pypaInstallHook
    python3.pkgs.setuptools
    python3.pkgs.setuptools-scm
  ];
  propagatedBuildInputs = [
    python3.pkgs.numpy
    python3.pkgs.orjson
    python3.pkgs.tqdm
  ];

  nativeCheckInputs = [
    python3.pkgs.pythonImportsCheckHook
  ];

  doCheck = true;

  pythonImportsCheck = [ "vicinity" ];

  passthru = {
    pythonModule = python3;
    updateScript = gitUpdater {
      rev-prefix = "v";
    };
  };

  meta = {
    platforms = lib.platforms.linux;
    maintainers = with lib.maintainers; [ colinsane ];
  };
})
