{
  fetchFromGitHub,
  gitUpdater,
  lib,
  python3,
  stdenv,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "skeletoken";
  version = "0.6.1";

  src = fetchFromGitHub {
    owner = "stephantul";
    repo = "skeletoken";
    tag = "v${finalAttrs.version}";
    hash = "sha256-2pi4aTp/W4O3v+VyJmaIrwFbemZbYgiLvq76DwjJWtw=";
  };

  nativeBuildInputs = [
    python3.pkgs.pypaBuildHook
    python3.pkgs.pypaInstallHook
    python3.pkgs.setuptools
    python3.pkgs.setuptools-scm
  ];

  propagatedBuildInputs = [
    python3.pkgs.tokenizers
    python3.pkgs.pydantic
    python3.pkgs.transformers
    python3.pkgs.protobuf
    python3.pkgs.regex
  ];

  nativeCheckInputs = [
    python3.pkgs.pytestCheckHook
    python3.pkgs.pythonImportsCheckHook
    python3.pkgs.pytest-cov
  ];

  # pyproject.toml specifies these test dependencies:
  # integration = [
  #   "model2vec",
  #   "sentence-transformers",
  #   "pylate"
  # ]
  # but model2vec would be a circular dep (unless i disable its checkPhase).
  # but, pyunit doesn't even run `integration` tests by default, so this is all moot??
  checkInputs = [
    python3.pkgs.sentence-transformers
  ];

  doCheck = true;

  pythonImportsCheck = [ "skeletoken" ];

  passthru = {
    pythonModule = python3;
    updateScript = gitUpdater {
      rev-prefix = "v";
    };
  };

  meta = {
    platforms = lib.platforms.linux;
    broken = stdenv.hostPlatform.isMusl;
  };
})
