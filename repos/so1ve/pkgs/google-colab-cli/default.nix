{
  callPackage,
  fetchPypi,
  lib,
  python3Packages,
  source ? callPackage ./source.nix { },
  versionCheckHook,
  writableTmpDirAsHomeHook,
}:

let
  jupyter-mimetypes = python3Packages.buildPythonPackage (finalAttrs: {
    pname = "jupyter-mimetypes";
    version = "0.3.0";
    pyproject = true;

    src = fetchPypi {
      pname = "jupyter_mimetypes";
      inherit (finalAttrs) version;
      hash = "sha256-bQhwpWzggQ6cJWvsCRoo+uP0Dbyb+52xnDVIPWzITD0=";
    };

    build-system = [ python3Packages.hatchling ];
    dependencies = with python3Packages; [
      ipython
      typing-extensions
    ];
    pythonImportsCheck = [ "jupyter_mimetypes" ];
  });

  # Colab pins this release, which only ships a pure Python wheel on PyPI.
  jupyter-kernel-client = python3Packages.buildPythonPackage (finalAttrs: {
    pname = "jupyter-kernel-client";
    version = "0.9.0";
    format = "wheel";

    src = fetchPypi {
      pname = "jupyter_kernel_client";
      inherit (finalAttrs) version;
      format = "wheel";
      dist = "py3";
      python = "py3";
      hash = "sha256-d6y48vc42XYl1r0B7ozyHE1ZeQt7pGQQhxLbOHBBbyA=";
    };

    dependencies = with python3Packages; [
      jupyter-client
      jupyter-core
      jupyter-mimetypes
      requests
      traitlets
      typing-extensions
      websocket-client
    ];
    pythonImportsCheck = [ "jupyter_kernel_client" ];
  });
in
python3Packages.buildPythonApplication (finalAttrs: {
  pname = "google-colab-cli";
  inherit (source) version src;
  pyproject = true;

  build-system = with python3Packages; [
    hatch-vcs
    hatchling
  ];
  env.SETUPTOOLS_SCM_PRETEND_VERSION = finalAttrs.version;

  dependencies = with python3Packages; [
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

  nativeCheckInputs = with python3Packages; [
    pytestCheckHook
    pytest-mock
    writableTmpDirAsHomeHook
  ];
  enabledTestPaths = [ "tests" ];
  # The Git-based release notice publisher is not part of the installed CLI.
  disabledTestPaths = [ "tests/test_notices_tool.py" ];

  nativeInstallCheckInputs = [ versionCheckHook ];
  versionCheckProgramArg = "version";

  meta = {
    description = "Manage Google Colab runtimes and run code from the command line";
    homepage = "https://github.com/googlecolab/google-colab-cli";
    license = lib.licenses.asl20;
    mainProgram = "colab";
    platforms = lib.platforms.linux;
  };
})
