{
  lib,
  buildPythonPackage,
  fetchFromGitHub,
  hatchling,
  hatch-vcs,
  click,
  filelock,
  google-auth,
  google-auth-oauthlib,
  html2text,
  jupyter-kernel-client,
  keyring,
  nbformat,
  packaging,
  prompt-toolkit,
  pydantic,
  pygments,
  requests,
  rich,
  typer,
  typing-extensions,
  websocket-client,
  git,
  pytestCheckHook,
  pytest-mock,
  writableTmpDirAsHomeHook,
}:
buildPythonPackage rec {
  pname = "google-colab-cli";
  version = "0.8.1";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "googlecolab";
    repo = "google-colab-cli";
    tag = "v${version}";
    hash = "sha256-ANGYG4zZcP8ILxQlDUQiPvBZ4v8DbEzv5whrKvzR/SM=";
  };

  env.SETUPTOOLS_SCM_PRETEND_VERSION = version;

  build-system = [
    hatchling
    hatch-vcs
  ];

  dependencies = [
    click
    filelock
    google-auth
    google-auth-oauthlib
    html2text
    jupyter-kernel-client
    keyring
    nbformat
    packaging
    prompt-toolkit
    pydantic
    pygments
    requests
    rich
    typer
    typing-extensions
    websocket-client
  ];

  nativeCheckInputs = [
    git
    pytestCheckHook
    pytest-mock
    writableTmpDirAsHomeHook
  ];

  pythonImportsCheck = [ "colab_cli" ];

  postInstall = ''
    install -Dm644 skills/colab-operator/SKILL.md \
      "$out/share/google-colab-cli/skills/colab-operator/SKILL.md"
  '';

  meta = {
    description = "CLI for interacting with Google Colab";
    homepage = "https://github.com/googlecolab/google-colab-cli";
    license = lib.licenses.asl20;
    mainProgram = "colab";
  };
}
